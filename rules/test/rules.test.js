// Every write the app makes must pass firestore.rules, and the cheats next
// to them must fail. Run with `npm test` in rules/ (starts the emulator).

import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import assert from 'node:assert/strict';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  addDoc,
  collection,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

import * as app from './app.js';

const { DAY, HOUR } = app;

let env;

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@bidcar.test` }).firestore();

// Writes test data with the rules switched off.
async function seed(fn) {
  await env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));
}

async function read(path) {
  let data;
  await seed(async (db) => {
    data = (await getDoc(doc(db, ...path.split('/')))).data();
  });
  return data;
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-bidcar',
    firestore: {
      rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(() => env.cleanup());

// s1, s2: sellers. b1, b2: buyers. insp: an inspector.
// cityA (s1, 30 lakh, deposit 25k), cityB (s2, 15 lakh, 10k),
// cityC (s2, 60 lakh, 50k): all open for 3 more days.
beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (db) => {
    for (const uid of ['s1', 's2', 'b1', 'b2']) {
      await setDoc(doc(db, 'users', uid), { email: `${uid}@bidcar.test`, name: uid, role: 'user' });
    }
    await setDoc(doc(db, 'users', 'insp'), { email: 'insp@bidcar.test', name: 'Insp', role: 'inspector' });
    await setDoc(doc(db, 'listings', 'cityA'), app.listingData('s1', 3000000));
    await setDoc(doc(db, 'listings', 'cityB'), app.listingData('s2', 1500000));
    await setDoc(doc(db, 'listings', 'cityC'), app.listingData('s2', 6000000));
    await setDoc(doc(db, 'wallets', 'b1'), { balance: 500000, held: 0, ref: null });
    await setDoc(doc(db, 'wallets', 'b2'), { balance: 500000, held: 0, ref: null });
  });
});

describe('profiles', () => {
  it('a new member signs up as a member', async () => {
    await assertSucceeds(app.signUp(as('new'), 'new', 'New', 'New@BidCar.test'));
  });

  it("can't sign up as an inspector", async () => {
    await assertFails(
      setDoc(doc(as('new'), 'users', 'new'), {
        email: 'new@bidcar.test',
        name: 'New',
        role: 'inspector',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it("can't promote themselves later", async () => {
    await assertFails(updateDoc(doc(as('b1'), 'users', 'b1'), { role: 'inspector' }));
  });

  it("can read only their own profile", async () => {
    await assertSucceeds(getDoc(doc(as('b1'), 'users', 'b1')));
    await assertFails(getDoc(doc(as('b1'), 'users', 's1')));
  });

  it('favourites belong to their owner', async () => {
    await assertSucceeds(app.setFavourite(as('b1'), 'b1', 'cityA', true));
    await assertSucceeds(app.setFavourite(as('b1'), 'b1', 'cityA', false));
    await assertFails(app.setFavourite(as('b2'), 'b1', 'cityA', true));
  });
});

describe('inspection', () => {
  it('a member requests an inspection', async () => {
    await assertSucceeds(app.requestInspection(as('s1'), 's1', 'Seller'));
  });

  it("can't request one for someone else, or pre-published", async () => {
    await assertFails(app.requestInspection(as('s1'), 's2', 'Seller'));
    await assertFails(
      addDoc(collection(as('s1'), 'inspectionRequests'), {
        ...app.newRequest('s1', 'Seller'),
        status: 'published',
      }),
    );
  });

  it('only inspectors see the queue; sellers see their own requests', async () => {
    await app.requestInspection(as('s1'), 's1', 'Seller');
    const open = (db) =>
      getDocs(query(collection(db, 'inspectionRequests'), where('status', 'in', ['pending', 'inProgress'])));
    await assertSucceeds(open(as('insp')));
    await assertFails(open(as('b1')));
    await assertSucceeds(getDocs(query(collection(as('s1'), 'inspectionRequests'), where('sellerId', '==', 's1'))));
  });

  it('an inspector claims, then publishes', async () => {
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await assertSucceeds(app.claim(as('insp'), id, 'insp', 'Insp'));
    await assertSucceeds(app.publish(as('insp'), id, app.listingData('s1', 3000000, { endsIn: 7 * DAY })));
  });

  it("members can't claim, publish, or list a car themselves", async () => {
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await assertFails(app.claim(as('s1'), id, 's1', 'Me'));
    await assertFails(setDoc(doc(as('s1'), 'listings', 'mine'), app.listingData('s1', 3000000)));
  });

  it("a second inspector can't take a claimed car", async () => {
    await seed((db) => setDoc(doc(db, 'users', 'insp2'), { email: 'x', name: 'I2', role: 'inspector' }));
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await app.claim(as('insp'), id, 'insp', 'Insp');
    await assertFails(
      updateDoc(doc(as('insp2'), 'inspectionRequests', id), {
        status: 'inProgress',
        inspectorId: 'insp2',
        inspectorName: 'I2',
      }),
    );
  });

  it('the demo button (inspector) publishes cars and offers', async () => {
    const db = as('insp');
    await assertSucceeds(setDoc(doc(db, 'listings', 'demo-1'), app.listingData('demo-seller', 2500000, { highestBid: 2000000, offerCount: 1 })));
    await assertSucceeds(
      setDoc(doc(db, 'listings', 'demo-1', 'offers', 'demo-offer-0'), {
        buyerId: 'demo-buyer',
        buyerName: 'Ali',
        amount: 2000000,
        status: 'pending',
        createdAt: Timestamp.now(),
        window: 1,
        bidId: null,
      }),
    );
    // Pressing it again overwrites them.
    await assertSucceeds(setDoc(doc(db, 'listings', 'demo-1'), app.listingData('demo-seller', 2500000)));
  });
});

describe('wallet and bids', () => {
  it('tops up demo money', async () => {
    await assertSucceeds(app.topUp(as('b1'), 'b1'));
    await assertSucceeds(app.topUp(as('new'), 'new'));
  });

  it("can't print money or touch someone else's wallet", async () => {
    await assertFails(app.topUp(as('b1'), 'b1', 10000000));
    await assertFails(setDoc(doc(as('b1'), 'wallets', 'b1'), { balance: 9000000, held: 0, ref: null }));
    await assertFails(app.topUp(as('b1'), 'b2'));
    await assertFails(getDoc(doc(as('b1'), 'wallets', 'b2')));
  });

  it('a group holds the deposit of its dearest car', async () => {
    const bidId = await assertSucceeds(app.createBid(as('b1'), 'b1', ['cityA', 'cityB']));
    assert.deepEqual(await read('wallets/b1'), { balance: 475000, held: 25000, ref: bidId });
  });

  it('a single bid holds its band', async () => {
    await assertSucceeds(app.createBid(as('b1'), 'b1', ['cityC']));
    assert.equal((await read('wallets/b1')).held, 50000);
  });

  it("can't hold less than the band", async () => {
    await assertFails(app.createBid(as('b1'), 'b1', ['cityC'], { deposit: 10000 }));
  });

  it("can't make a bid without holding the deposit", async () => {
    await assertFails(
      setDoc(doc(as('b1'), 'bids', 'free'), {
        buyerId: 'b1',
        type: 'single',
        listingIds: ['cityA'],
        deposit: 25000,
        status: 'active',
        wonListingId: null,
        createdAt: Timestamp.now(),
        pendingChoice: null,
      }),
    );
  });

  it("can't bid on their own car or a closed one", async () => {
    await assertFails(app.createBid(as('s1'), 's1', ['cityA']));
    await seed((db) => setDoc(doc(db, 'listings', 'closed'), app.listingData('s2', 2000000, { endsIn: -HOUR })));
    await assertFails(app.createBid(as('b1'), 'b1', ['closed']));
  });

  it('adds a dearer car to a group, holding only the difference', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await assertSucceeds(app.addToGroup(as('b1'), bidId, 'b1', 'cityC'));
    assert.deepEqual(await read('wallets/b1'), { balance: 450000, held: 50000, ref: bidId });
  });

  it("can't take the deposit back while the cars are still open", async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA']);
    const db = as('b1');
    await assertFails(
      writeBatch(db)
        .set(doc(db, 'wallets', 'b1'), { balance: 500000, held: 0, ref: bidId })
        .update(doc(db, 'bids', bidId), { status: 'released' })
        .commit(),
    );
  });

  it('gets the deposit back once every car has closed', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await seed(async (db) => {
      await updateDoc(doc(db, 'listings', 'cityA'), { windowEndsAt: Timestamp.fromMillis(Date.now() - HOUR) });
      await updateDoc(doc(db, 'listings', 'cityB'), { status: 'sold' });
    });
    await assertSucceeds(app.settle(as('b1'), { bidId, buyerId: 'b1' }));
    assert.equal((await read(`bids/${bidId}`)).status, 'released');
    assert.deepEqual(await read('wallets/b1'), { balance: 500000, held: 0, ref: bidId });
  });

  it('drops a closed car but keeps the deposit for the rest', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await seed((db) => updateDoc(doc(db, 'listings', 'cityB'), { status: 'sold' }));
    await assertSucceeds(app.settle(as('b1'), { bidId, buyerId: 'b1' }));
    assert.deepEqual((await read(`bids/${bidId}`)).listingIds, ['cityA']);
  });

  it("can't drop a car that is still open", async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await assertFails(updateDoc(doc(as('b1'), 'bids', bidId), { listingIds: ['cityA'] }));
  });

  it('only the buyer lists their bids', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    const mine = (db, uid) => getDocs(query(collection(db, 'bids'), where('buyerId', '==', uid)));
    await assertSucceeds(mine(as('b1'), 'b1'));
    await assertFails(mine(as('b2'), 'b1'));
  });
});

describe('offers', () => {
  it('places an offer, and the old top bidder hears they were outbid', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.createBid(as('b2'), 'b2', ['cityA']);
    await assertSucceeds(app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2500000 }));
    await assertSucceeds(app.placeOffer(as('b2'), { listingId: 'cityA', buyerId: 'b2', amount: 2600000 }));
    const l = await read('listings/cityA');
    assert.equal(l.highestBid, 2600000);
    assert.equal(l.topBidderId, 'b2');
  });

  it('needs an active bid on the car', async () => {
    await assertFails(
      (async () => {
        const db = as('b1');
        const offerRef = doc(collection(db, 'listings', 'cityA', 'offers'));
        await writeBatch(db)
          .set(offerRef, {
            buyerId: 'b1',
            buyerName: 'B1',
            amount: 2500000,
            status: 'pending',
            createdAt: serverTimestamp(),
            window: 1,
            bidId: 'made-up',
          })
          .update(doc(db, 'listings', 'cityA'), {
            highestBid: 2500000,
            topBidderId: 'b1',
            offerCount: 1,
            topOfferId: offerRef.id,
          })
          .commit();
      })(),
    );
  });

  it('refuses offers below half the price, above double, or under the step', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.createBid(as('b2'), 'b2', ['cityA']);
    await assertFails(app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 1400000 }));
    await assertFails(app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 6100000 }));
    await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2500000 });
    await assertFails(app.placeOffer(as('b2'), { listingId: 'cityA', buyerId: 'b2', amount: 2505000 }));
  });

  it("refuses offers once the window has closed (server clock)", async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await seed((db) => updateDoc(doc(db, 'listings', 'cityA'), { windowEndsAt: Timestamp.fromMillis(Date.now() - 1000) }));
    await assertFails(app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2500000 }));
  });

  it("can't fake a top offer with no offer behind it", async () => {
    await assertFails(
      updateDoc(doc(as('b1'), 'listings', 'cityA'), {
        highestBid: 5000000,
        topBidderId: 'b1',
        offerCount: 1,
        topOfferId: 'nothing',
      }),
    );
  });

  it("can't send fake notes to a stranger", async () => {
    await assertFails(
      addDoc(collection(as('b1'), 'users', 'b2', 'activity'), {
        type: 'won',
        title: 'You won a car!',
        body: 'Send money to...',
        listingId: 'cityA',
        read: false,
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('reads and marks their own notes, and only that', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2500000 });
    const notes = await getDocs(collection(as('s1'), 'users', 's1', 'activity'));
    assert.equal(notes.size, 1);
    await assertSucceeds(app.markRead(as('s1'), 's1', notes.docs[0].id));
    await assertFails(updateDoc(doc(as('s1'), 'users', 's1', 'activity', notes.docs[0].id), { title: 'Edited' }));
    await assertFails(getDocs(collection(as('b2'), 'users', 's1', 'activity')));
  });
});

describe('accepting', () => {
  it("sells the buyer's single bid: offer accepted, rivals declined, bid won", async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    const b2Bid = await app.createBid(as('b2'), 'b2', ['cityA']);
    await app.placeOffer(as('b2'), { listingId: 'cityA', buyerId: 'b2', amount: 2500000 });
    const top = await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 });
    await assertSucceeds(app.acceptOffer(as('s1'), { listingId: 'cityA', offerId: top, sellerId: 's1' }));
    assert.equal((await read('listings/cityA')).status, 'sold');
    assert.equal((await read(`bids/${b2Bid}`)).status, 'active');
  });

  it('accepting with many rival offers stays within the rules limits', async () => {
    const buyers = ['b1', 'b2', 'b3', 'b4', 'b5', 'b6', 'b7', 'b8'];
    await seed(async (db) => {
      for (const uid of buyers.slice(2)) {
        await setDoc(doc(db, 'wallets', uid), { balance: 500000, held: 0, ref: null });
      }
    });
    let top;
    for (const [i, uid] of buyers.entries()) {
      await app.createBid(as(uid), uid, ['cityA']);
      top = await app.placeOffer(as(uid), { listingId: 'cityA', buyerId: uid, amount: 2000000 + i * 100000 });
    }
    await assertSucceeds(app.acceptOffer(as('s1'), { listingId: 'cityA', offerId: top, sellerId: 's1' }));
    const declined = await getDocs(
      query(collection(as('s1'), 'listings', 'cityA', 'offers'), where('status', '==', 'declined')),
    );
    assert.equal(declined.size, 7);
  });

  it('only the seller accepts', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    const top = await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 });
    await assertFails(
      updateDoc(doc(as('b2'), 'listings', 'cityA'), { status: 'sold', acceptedOfferId: top, soldAt: serverTimestamp() }),
    );
  });

  it("winning a group's top car withdraws the buyer's other offers, even on other sellers' cars", async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await app.createBid(as('b2'), 'b2', ['cityB']);
    await app.placeOffer(as('b2'), { listingId: 'cityB', buyerId: 'b2', amount: 1000000 });
    await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    const onA = await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 });
    await assertSucceeds(app.acceptOffer(as('s1'), { listingId: 'cityA', offerId: onA, sellerId: 's1' }));
    assert.equal((await read(`bids/${bidId}`)).status, 'won');
    const b = await read('listings/cityB');
    assert.equal(b.topBidderId, 'b2');
    assert.equal(b.highestBid, 1000000);
  });

  it('a lower car in a group is held for 24 hours while the buyer chooses', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    await assertSucceeds(app.acceptOffer(as('s2'), { listingId: 'cityB', offerId: onB, sellerId: 's2' }));
    assert.equal((await read('listings/cityB')).reservedFor, 'b1');
    assert.equal((await read(`bids/${bidId}`)).pendingChoice.listingId, 'cityB');
  });

  it("can't sell a lower group car outright while a higher one is open", async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    const db = as('s2');
    await assertFails(
      writeBatch(db)
        .update(doc(db, 'listings', 'cityB'), { status: 'sold', acceptedOfferId: onB, soldAt: serverTimestamp() })
        .update(doc(db, 'listings', 'cityB', 'offers', onB), { status: 'accepted' })
        .update(doc(db, 'bids', bidId), { status: 'won', wonListingId: 'cityB', pendingChoice: null })
        .commit(),
    );
  });

  it('the buyer takes the held car', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 });
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    await app.acceptOffer(as('s2'), { listingId: 'cityB', offerId: onB, sellerId: 's2' });
    await assertSucceeds(app.choose(as('b1'), { bidId, buyerId: 'b1', take: true }));
    assert.equal((await read('listings/cityB')).status, 'sold');
    assert.equal((await read('listings/cityA')).topBidderId, null);
  });

  it('the buyer lets the held car go to wait for a higher one', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    await app.createBid(as('b2'), 'b2', ['cityB']);
    await app.placeOffer(as('b2'), { listingId: 'cityB', buyerId: 'b2', amount: 1000000 });
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    await app.acceptOffer(as('s2'), { listingId: 'cityB', offerId: onB, sellerId: 's2' });
    await assertSucceeds(app.choose(as('b1'), { bidId, buyerId: 'b1', take: false }));
    assert.deepEqual((await read(`bids/${bidId}`)).listingIds, ['cityA']);
    assert.equal((await read('listings/cityB')).topBidderId, 'b2');
  });

  it("can't let it go after the 24 hours; settling makes it theirs", async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    await app.acceptOffer(as('s2'), { listingId: 'cityB', offerId: onB, sellerId: 's2' });
    const past = Timestamp.fromMillis(Date.now() - HOUR);
    await seed(async (db) => {
      await updateDoc(doc(db, 'listings', 'cityB'), { reservedUntil: past });
      await updateDoc(doc(db, 'bids', bidId), { 'pendingChoice.deadline': past });
    });
    await assertFails(app.choose(as('b1'), { bidId, buyerId: 'b1', take: false }));
    await assertSucceeds(app.settle(as('b1'), { bidId, buyerId: 'b1' }));
    assert.equal((await read(`bids/${bidId}`)).status, 'won');
  });
});

describe('after winning', () => {
  async function winCityA() {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA']);
    const offer = await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 });
    await app.acceptOffer(as('s1'), { listingId: 'cityA', offerId: offer, sellerId: 's1' });
    return bidId;
  }

  it('handover: the hold ends', async () => {
    const bidId = await winCityA();
    await assertSucceeds(app.finishWon(as('b1'), { bidId, buyerId: 'b1', backOut: false }));
    assert.deepEqual(await read('wallets/b1'), { balance: 475000, held: 0, ref: bidId });
  });

  it('backing out pays 70% to the seller and puts the car back', async () => {
    const bidId = await winCityA();
    await assertSucceeds(app.finishWon(as('b1'), { bidId, buyerId: 'b1', backOut: true }));
    assert.equal((await read('wallets/s1')).balance, 17500);
    assert.equal((await read('listings/cityA')).status, 'live');
  });

  it('a buyer who let the 24 hours run out can still back out', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA', 'cityB']);
    const onB = await app.placeOffer(as('b1'), { listingId: 'cityB', buyerId: 'b1', amount: 1100000 });
    await app.acceptOffer(as('s2'), { listingId: 'cityB', offerId: onB, sellerId: 's2' });
    const past = Timestamp.fromMillis(Date.now() - HOUR);
    await seed(async (db) => {
      await updateDoc(doc(db, 'listings', 'cityB'), { reservedUntil: past });
      await updateDoc(doc(db, 'bids', bidId), { 'pendingChoice.deadline': past });
    });
    await assertSucceeds(app.finishWon(as('b1'), { bidId, buyerId: 'b1', backOut: true }));
    assert.equal((await read('wallets/s2')).balance, 17500);
    assert.equal((await read('listings/cityB')).reservedFor, null);
  });

  it("can't pay the seller a made-up amount", async () => {
    const bidId = await winCityA();
    const db = as('b1');
    await assertFails(
      writeBatch(db)
        .set(doc(db, 'wallets', 's1'), { balance: 5000000, ref: bidId }, { merge: true })
        .update(doc(db, 'bids', bidId), { status: 'forfeited', wonListingId: 'cityA', pendingChoice: null })
        .commit(),
    );
  });

  it("can't take the car back off the market without forfeiting", async () => {
    await winCityA();
    await assertFails(
      updateDoc(doc(as('b1'), 'listings', 'cityA'), {
        status: 'live',
        acceptedOfferId: null,
        reservedFor: null,
        reservedUntil: null,
        highestBid: null,
        topBidderId: null,
        topOfferId: null,
      }),
    );
  });
});

describe('renewing and re-inspection', () => {
  beforeEach(() =>
    seed(async (db) => {
      await setDoc(doc(db, 'listings', 'closed'), app.listingData('s1', 3000000, { endsIn: -HOUR }));
      await setDoc(doc(db, 'listings', 'lastWindow'), app.listingData('s1', 3000000, { endsIn: -HOUR, windowNumber: 4 }));
    }),
  );

  it('the seller renews a closed window, lowering the price', async () => {
    await assertSucceeds(app.renew(as('s1'), 'closed', 's1', 2800000));
    const l = await read('listings/closed');
    assert.equal(l.windowNumber, 2);
    assert.equal(l.previousAskingPrice, 3000000);
  });

  it('earlier bidders hear the car is back', async () => {
    await seed((db) =>
      setDoc(doc(db, 'listings', 'closed', 'offers', 'old'), {
        buyerId: 'b1',
        buyerName: 'B1',
        amount: 2000000,
        status: 'pending',
        createdAt: Timestamp.now(),
        window: 1,
        bidId: null,
      }),
    );
    await assertSucceeds(app.renew(as('s1'), 'closed', 's1'));
    assert.equal((await getDocs(collection(as('b1'), 'users', 'b1', 'activity'))).size, 1);
  });

  it("can't renew an open window, someone else's car, or raise the price", async () => {
    await assertFails(app.renew(as('s1'), 'cityA', 's1'));
    await assertFails(app.renew(as('s2'), 'closed', 's2'));
    await assertFails(
      updateDoc(doc(as('s1'), 'listings', 'closed'), {
        windowNumber: 2,
        windowEndsAt: Timestamp.fromMillis(Date.now() + 7 * DAY),
        highestBid: null,
        topBidderId: null,
        topOfferId: null,
        offerCount: 0,
        askingPrice: 3500000,
        previousAskingPrice: 3000000,
      }),
    );
  });

  it("can't fake a 'Price lowered' badge", async () => {
    await assertFails(
      updateDoc(doc(as('s1'), 'listings', 'closed'), {
        windowNumber: 2,
        windowEndsAt: Timestamp.fromMillis(Date.now() + 7 * DAY),
        highestBid: null,
        topBidderId: null,
        topOfferId: null,
        offerCount: 0,
        previousAskingPrice: 9000000,
      }),
    );
  });

  it('after the free renewals: re-inspection, not a fifth window', async () => {
    await assertFails(app.renew(as('s1'), 'lastWindow', 's1'));
    await assertSucceeds(app.requestReinspection(as('s1'), 'lastWindow', 's1', 'Seller'));
    assert.equal((await read('listings/lastWindow')).status, 'withdrawn');
  });

  it("can't withdraw a car early", async () => {
    await assertFails(updateDoc(doc(as('s1'), 'listings', 'closed'), { status: 'withdrawn' }));
  });
});

describe('managers', () => {
  const inspector = (uid) => ({ email: `${uid}@bidcar.test`, name: uid, role: 'inspector' });

  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'users', 'boss'), { email: 'boss@bidcar.test', name: 'Boss', role: 'manager' });
      await setDoc(doc(db, 'users', 'boss2'), { email: 'boss2@bidcar.test', name: 'Boss 2', role: 'manager' });
      await setDoc(doc(db, 'users', 'insp2'), inspector('insp2'));
    });
  });

  it('nobody can become or make a manager through the app', async () => {
    await assertFails(
      setDoc(doc(as('new'), 'users', 'new'), {
        email: 'new@bidcar.test', name: 'New', role: 'manager', createdAt: serverTimestamp(),
      }),
    );
    await assertFails(updateDoc(doc(as('b1'), 'users', 'b1'), { role: 'manager' }));
    await assertFails(updateDoc(doc(as('insp'), 'users', 'insp'), { role: 'manager' }));
    await assertFails(updateDoc(doc(as('boss'), 'users', 'b1'), { role: 'manager' }));
    await assertFails(app.addInspector(as('boss'), 'x1', 'boss', { role: 'manager' }));
  });

  it('a manager adds an inspector; nobody else can', async () => {
    await assertSucceeds(app.addInspector(as('boss'), 'x1', 'boss'));
    await assertFails(app.addInspector(as('b1'), 'x2', 'b1'));
    await assertFails(app.addInspector(as('insp'), 'x2', 'insp'));
    await assertFails(app.addInspector(as('boss'), 'x2', 'boss', { mustChangePassword: false }));
  });

  it("can't turn a member into an inspector", async () => {
    await assertFails(updateDoc(doc(as('boss'), 'users', 'b1'), { role: 'inspector' }));
    await assertFails(app.addInspector(as('boss'), 'b1', 'boss'));
  });

  it('a new inspector works only after changing the password', async () => {
    await app.addInspector(as('boss'), 'x1', 'boss');
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await assertFails(app.claim(as('x1'), id, 'x1', 'New'));
    await assertSucceeds(updateDoc(doc(as('x1'), 'users', 'x1'), { mustChangePassword: false }));
    await assertSucceeds(app.claim(as('x1'), id, 'x1', 'New'));
  });

  it('only managers list everyone', async () => {
    const people = (db, role) => getDocs(query(collection(db, 'users'), where('role', '==', role)));
    await assertSucceeds(people(as('boss'), 'inspector'));
    await assertSucceeds(getDocs(collection(as('boss'), 'users')));
    await assertFails(people(as('insp'), 'inspector'));
    await assertFails(getDocs(collection(as('b1'), 'users')));
  });

  it('a suspended member can read but not trade, until restored', async () => {
    await assertSucceeds(app.setSuspended(as('boss'), 'b1', true, 'Fake offers'));
    await assertFails(app.createBid(as('b1'), 'b1', ['cityA']));
    await assertFails(app.requestInspection(as('b1'), 'b1', 'B1'));
    await assertSucceeds(getDoc(doc(as('b1'), 'users', 'b1')));
    await assertFails(updateDoc(doc(as('b1'), 'users', 'b1'), { suspended: false }));
    await assertSucceeds(app.setSuspended(as('boss'), 'b1', false));
    await assertSucceeds(app.createBid(as('b1'), 'b1', ['cityA']));
  });

  it('suspending mid-bid stops new offers and accepting', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.createBid(as('b2'), 'b2', ['cityA']);
    const offerId = await app.placeOffer(as('b2'), { listingId: 'cityA', buyerId: 'b2', amount: 2600000 });
    await app.setSuspended(as('boss'), 'b1', true, 'x');
    await app.setSuspended(as('boss'), 's1', true, 'x');
    await assertFails(app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2700000 }));
    await assertFails(app.acceptOffer(as('s1'), { listingId: 'cityA', offerId, sellerId: 's1' }));
  });

  it("can't suspend themselves or another manager; others can't suspend", async () => {
    await assertFails(app.setSuspended(as('boss'), 'boss', true, 'x'));
    await assertFails(app.setSuspended(as('boss'), 'boss2', true, 'x'));
    await assertFails(updateDoc(doc(as('insp'), 'users', 'b1'), { suspended: true }));
    await assertFails(updateDoc(doc(as('b1'), 'users', 'b2'), { suspended: true }));
  });

  it('a deactivated inspector loses the queue and their cars go back', async () => {
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await app.claim(as('insp'), id, 'insp', 'Insp');
    await assertSucceeds(app.setSuspended(as('boss'), 'insp', true));
    assert.equal((await read(`inspectionRequests/${id}`)).inspectorId, null);
    await assertFails(app.claim(as('insp'), id, 'insp', 'Insp'));
    await assertSucceeds(app.claim(as('insp2'), id, 'insp2', 'I2'));
  });

  it('assigns, moves and releases a request', async () => {
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await assertSucceeds(app.assign(as('boss'), id, 'insp', 'Insp'));
    await assertFails(app.claim(as('insp2'), id, 'insp2', 'I2').catch(() => updateDoc(
      doc(as('insp2'), 'inspectionRequests', id),
      { status: 'inProgress', inspectorId: 'insp2', inspectorName: 'I2' },
    )));
    await assertSucceeds(app.claim(as('insp'), id, 'insp', 'Insp'));
    await assertSucceeds(app.assign(as('boss'), id, 'insp2', 'I2'));
    // The first inspector can no longer publish it.
    await assertFails(app.publish(as('insp'), id, app.listingData('s1', 3000000)));
    await assertSucceeds(app.assign(as('boss'), id, null, null));
  });

  it("can't assign to a member or a deactivated inspector, or once published", async () => {
    const id = await app.requestInspection(as('s1'), 's1', 'Seller');
    await assertFails(app.assign(as('boss'), id, 'b1', 'B1'));
    await app.setSuspended(as('boss'), 'insp2', true);
    await assertFails(app.assign(as('boss'), id, 'insp2', 'I2'));
    await assertFails(app.assign(as('insp'), id, 'insp', 'Insp'));
    await app.claim(as('insp'), id, 'insp', 'Insp');
    await app.publish(as('insp'), id, app.listingData('s1', 3000000));
    await assertFails(
      updateDoc(doc(as('boss'), 'inspectionRequests', id), { status: 'pending', inspectorId: null, inspectorName: null }),
    );
  });

  it('takes a live listing down and tells the seller; deposits come back', async () => {
    const bidId = await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.placeOffer(as('b1'), { listingId: 'cityA', buyerId: 'b1', amount: 2600000 });
    await assertSucceeds(app.takeDown(as('boss'), 'cityA', 'Wrong papers'));
    assert.equal((await read('listings/cityA')).status, 'withdrawn');
    await assertSucceeds(app.settle(as('b1'), { bidId, buyerId: 'b1' }));
    assert.equal((await read('wallets/b1')).balance, 500000);
  });

  it("can't take down a sold or held car, and others can't at all", async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'listings', 'gone'), app.listingData('s1', 3000000, { status: 'sold' }));
      await setDoc(doc(db, 'listings', 'held'), app.listingData('s1', 3000000, { reservedFor: 'b1', reservedUntil: HOUR }));
    });
    await assertFails(app.takeDown(as('boss'), 'gone', 'x'));
    await assertFails(app.takeDown(as('boss'), 'held', 'x'));
    await assertFails(app.takeDown(as('b1'), 'cityA', 'x'));
    await assertFails(app.takeDown(as('s2'), 'cityA', 'x'));
  });

  it("managers don't trade or edit prices, offers and wallets", async () => {
    await seed((db) => setDoc(doc(db, 'wallets', 'boss'), { balance: 500000, held: 0, ref: null }));
    await assertFails(app.createBid(as('boss'), 'boss', ['cityA']));
    await assertFails(app.requestInspection(as('boss'), 'boss', 'Boss'));
    await assertFails(updateDoc(doc(as('boss'), 'listings', 'cityA'), { askingPrice: 100000 }));
    await assertFails(updateDoc(doc(as('boss'), 'wallets', 'b1'), { balance: 0 }));
    await assertFails(getDoc(doc(as('boss'), 'wallets', 'b1')));
  });

  it('members can\'t send a fake "taken down" note', async () => {
    await assertFails(
      addDoc(collection(as('b1'), 'users', 's1', 'activity'), {
        type: 'takenDown', title: 'x', body: 'y', listingId: 'cityA', read: false, createdAt: serverTimestamp(),
      }),
    );
  });
});

describe('two buyers at the same moment', () => {
  it('equal offers sent together: exactly one is saved', async () => {
    await app.createBid(as('b1'), 'b1', ['cityA']);
    await app.createBid(as('b2'), 'b2', ['cityA']);
    const results = await Promise.allSettled(
      ['b1', 'b2'].map((buyerId) =>
        app.placeOffer(as(buyerId), { listingId: 'cityA', buyerId, amount: 2600000 }),
      ),
    );
    assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
    const car = await read('listings/cityA');
    assert.equal(car.offerCount, 1);
    assert.equal(car.highestBid, 2600000);
    await seed(async (db) => {
      const offers = await getDocs(collection(db, 'listings', 'cityA', 'offers'));
      assert.equal(offers.size, 1);
    });
  });
});
