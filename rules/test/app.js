// The app's Firestore writes, copied from the Dart data sources so the
// tests send exactly what the phone sends. Keep in step with:
//   lib/features/auth/data/datasources/auth_remote_data_source.dart
//   lib/features/inspection/data/datasources/inspection_remote_data_source.dart
//   lib/features/listings/data/datasources/listings_remote_data_source.dart
//   lib/features/offers/data/datasources/offers_remote_data_source.dart
//   lib/features/bidding/data/datasources/bidding_remote_data_source.dart
//   lib/features/management/data/datasources/management_remote_data_source.dart

import {
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

export const MINUTE = 60 * 1000;
export const HOUR = 60 * MINUTE;
export const DAY = 24 * HOUR;

export const band = (price) =>
  price < 2000000 ? 10000 : price <= 5000000 ? 25000 : 50000;

// A listing as ListingModel.toMap writes it.
export function listingData(sellerId, askingPrice, opts = {}) {
  const {
    endsIn = 3 * DAY,
    windowNumber = 1,
    highestBid = null,
    topBidderId = null,
    topOfferId,
    offerCount = 0,
    status = 'live',
    reservedFor = null,
    reservedUntil = null,
    acceptedOfferId = null,
  } = opts;
  const data = {
    sellerId,
    make: 'Honda',
    model: 'City',
    year: 2020,
    mileageKm: 40000,
    city: 'Karachi',
    askingPrice,
    transmission: 'Automatic',
    fuel: 'Petrol',
    status,
    highestBid,
    offerCount,
    topBidderId,
    acceptedOfferId,
    windowNumber,
    windowEndsAt: Timestamp.fromMillis(Date.now() + endsIn),
    previousAskingPrice: null,
    reservedFor,
    reservedUntil:
      reservedUntil == null ? null : Timestamp.fromMillis(Date.now() + reservedUntil),
    publishedAt: Timestamp.fromMillis(Date.now() - DAY),
    exteriorFrames: [],
    interiorFrames: [],
    interiorPhotos: [],
    hotspots: [],
  };
  if (topOfferId !== undefined) data.topOfferId = topOfferId;
  return data;
}

function windowEnds(l) {
  return (l.windowEndsAt ?? Timestamp.fromMillis(l.publishedAt.toMillis() + 7 * DAY)).toMillis();
}

// BiddingWindow.canAccept
export function canAccept(l, now = Date.now()) {
  if (l.status !== 'live' || l.reservedUntil != null) return false;
  if (now < windowEnds(l)) return true;
  const meaningful = l.highestBid != null && l.highestBid >= l.askingPrice * 0.85;
  return meaningful && now < windowEnds(l) + 48 * HOUR;
}

// Still able to go to a buyer: open, deciding or held for someone.
function inPlay(l, now = Date.now()) {
  if (l.status === 'live' && l.reservedUntil != null) {
    return now < l.reservedUntil.toMillis();
  }
  return canAccept(l, now);
}

function note(db, uid, type, title, body, listingId = null) {
  return [
    doc(collection(db, 'users', uid, 'activity')),
    { type, title, body, listingId, read: false, createdAt: serverTimestamp() },
  ];
}

// Auth

export function signUp(db, uid, name, email) {
  return setDoc(doc(db, 'users', uid), {
    email,
    name,
    role: 'user',
    createdAt: serverTimestamp(),
  });
}

// Inspection

export function carData(price = 3000000) {
  return {
    make: 'Honda',
    model: 'City',
    year: 2020,
    mileageKm: 40000,
    city: 'Karachi',
    askingPrice: price,
    transmission: 'Automatic',
    fuel: 'Petrol',
    address: 'Gulshan',
    phone: '03001234567',
    notes: '',
  };
}

export function newRequest(sellerId, sellerName, car = carData()) {
  return {
    sellerId,
    sellerName,
    status: 'pending',
    inspectorId: null,
    inspectorName: null,
    createdAt: serverTimestamp(),
    car,
  };
}

export async function requestInspection(db, sellerId, sellerName, car) {
  const ref = doc(collection(db, 'inspectionRequests'));
  await setDoc(ref, newRequest(sellerId, sellerName, car));
  return ref.id;
}

export function claim(db, requestId, inspectorId, inspectorName) {
  const ref = doc(db, 'inspectionRequests', requestId);
  return runTransaction(db, async (tx) => {
    const r = (await tx.get(ref)).data();
    if (r.status === 'published') throw new Error('published');
    if (r.inspectorId != null && r.inspectorId !== inspectorId) throw new Error('taken');
    tx.update(ref, { status: 'inProgress', inspectorId, inspectorName });
  });
}

export function publish(db, requestId, listing) {
  return writeBatch(db)
    .set(doc(db, 'listings', requestId), listing)
    .update(doc(db, 'inspectionRequests', requestId), { status: 'published' })
    .commit();
}

export async function requestReinspection(db, listingId, sellerId, sellerName) {
  const listingRef = doc(db, 'listings', listingId);
  const l = (await getDoc(listingRef)).data();
  const old = (await getDoc(doc(db, 'inspectionRequests', listingId))).data();
  const car = {
    ...carData(l.askingPrice),
    address: old?.car?.address ?? '',
    phone: old?.car?.phone ?? '',
    notes: old?.car?.notes ?? '',
  };
  const newRef = doc(collection(db, 'inspectionRequests'));
  await writeBatch(db)
    .set(newRef, { ...newRequest(sellerId, sellerName, car), reinspectionOf: listingId })
    .update(listingRef, { status: 'withdrawn' })
    .commit();
  return newRef.id;
}

// Listings

export function setFavourite(db, uid, listingId, saved) {
  const ref = doc(db, 'users', uid, 'favourites', listingId);
  return saved ? setDoc(ref, { savedAt: serverTimestamp() }) : deleteDoc(ref);
}

export async function renew(db, listingId, sellerId, newPrice) {
  const ref = doc(db, 'listings', listingId);
  const renewed = await runTransaction(db, async (tx) => {
    const l = (await tx.get(ref)).data();
    const price = newPrice ?? l.askingPrice;
    const lowered = price < l.askingPrice;
    const update = {
      windowNumber: (l.windowNumber ?? 1) + 1,
      windowEndsAt: Timestamp.fromMillis(Date.now() + 7 * DAY),
      highestBid: null,
      topBidderId: null,
      topOfferId: null,
      offerCount: 0,
      ...(lowered ? { askingPrice: price, previousAskingPrice: l.askingPrice } : {}),
    };
    tx.update(ref, update);
    return { ...l, ...update };
  });
  // Earlier bidders hear the car is back.
  const offers = await getDocs(
    query(collection(db, 'listings', listingId, 'offers'), where('window', '==', renewed.windowNumber - 1)),
  );
  const buyers = new Set(offers.docs.map((d) => d.data().buyerId));
  if (buyers.size) {
    const batch = writeBatch(db);
    for (const uid of buyers) {
      const [nref, data] = note(db, uid, 'renewed', 'The Honda City is back', 'Bidding is open again.', listingId);
      batch.set(nref, data);
    }
    await batch.commit();
  }
}

// Wallet and bids

export function topUp(db, uid, amount = 100000) {
  const ref = doc(db, 'wallets', uid);
  return runTransaction(db, async (tx) => {
    const w = (await tx.get(ref)).data() ?? {};
    tx.set(ref, { balance: (w.balance ?? 0) + amount, held: w.held ?? 0, ref: null });
  });
}

async function activeBids(db, uid) {
  const snap = await getDocs(
    query(collection(db, 'bids'), where('buyerId', '==', uid), where('status', '==', 'active')),
  );
  return snap.docs.map((d) => ({ id: d.id, ...d.data() }));
}

// `deposit` overrides the right amount, to test a cheat.
export async function createBid(db, buyerId, listingIds, { deposit: forced } = {}) {
  const ref = doc(collection(db, 'bids'));
  const walletRef = doc(db, 'wallets', buyerId);
  await runTransaction(db, async (tx) => {
    const cars = [];
    for (const id of listingIds) cars.push((await tx.get(doc(db, 'listings', id))).data());
    const w = (await tx.get(walletRef)).data() ?? {};
    const deposit = forced ?? Math.max(...cars.map((c) => band(c.askingPrice)));
    tx.set(walletRef, {
      balance: (w.balance ?? 0) - deposit,
      held: (w.held ?? 0) + deposit,
      ref: ref.id,
    });
    tx.set(ref, {
      buyerId,
      type: listingIds.length >= 2 ? 'group' : 'single',
      listingIds,
      deposit,
      status: 'active',
      wonListingId: null,
      createdAt: Timestamp.now(),
      pendingChoice: null,
    });
  });
  return ref.id;
}

export function addToGroup(db, bidId, buyerId, listingId) {
  const bidRef = doc(db, 'bids', bidId);
  const walletRef = doc(db, 'wallets', buyerId);
  return runTransaction(db, async (tx) => {
    const bid = (await tx.get(bidRef)).data();
    const car = (await tx.get(doc(db, 'listings', listingId))).data();
    const w = (await tx.get(walletRef)).data();
    const deposit = Math.max(bid.deposit, band(car.askingPrice));
    const extra = deposit - bid.deposit;
    tx.set(walletRef, { balance: w.balance - extra, held: w.held + extra, ref: bidId });
    tx.update(bidRef, { listingIds: [...bid.listingIds, listingId], deposit });
  });
}

// Offers

export async function placeOffer(db, { listingId, buyerId, buyerName = 'Buyer', amount }) {
  const bid = (await activeBids(db, buyerId)).find((b) => b.listingIds.includes(listingId));
  if (!bid) throw new Error('no bid');
  const listingRef = doc(db, 'listings', listingId);
  const offerRef = doc(collection(db, 'listings', listingId, 'offers'));
  await runTransaction(db, async (tx) => {
    const l = (await tx.get(listingRef)).data();
    await tx.get(doc(db, 'bids', bid.id));
    tx.set(offerRef, {
      buyerId,
      buyerName,
      amount,
      status: 'pending',
      createdAt: serverTimestamp(),
      window: l.windowNumber ?? 1,
      bidId: bid.id,
    });
    tx.update(listingRef, {
      highestBid: amount,
      topBidderId: buyerId,
      offerCount: (l.offerCount ?? 0) + 1,
      topOfferId: offerRef.id,
    });
    const [n1, d1] = note(db, l.sellerId, 'newOffer', 'New offer', 'On your Honda City.', listingId);
    tx.set(n1, d1);
    if (l.topBidderId != null && l.topBidderId !== buyerId) {
      const [n2, d2] = note(db, l.topBidderId, 'outbid', "You've been outbid", 'Someone beat you.', listingId);
      tx.set(n2, d2);
    }
  });
  return offerRef.id;
}

export async function acceptOffer(db, { listingId, offerId, sellerId }) {
  const others = await getDocs(
    query(collection(db, 'listings', listingId, 'offers'), where('status', '==', 'pending')),
  );
  const listingRef = doc(db, 'listings', listingId);
  const offerRef = doc(db, 'listings', listingId, 'offers', offerId);
  const now = Date.now();
  const wonBid = await runTransaction(db, async (tx) => {
    const l = (await tx.get(listingRef)).data();
    const offer = (await tx.get(offerRef)).data();
    if (l.sellerId !== sellerId) throw new Error('not seller');
    let bid = null;
    const higher = [];
    if (offer.bidId) {
      const snap = await tx.get(doc(db, 'bids', offer.bidId));
      bid = { id: snap.id, ...snap.data() };
      const priority = bid.listingIds.indexOf(listingId);
      for (const id of bid.listingIds.slice(0, priority)) {
        const h = (await tx.get(doc(db, 'listings', id))).data();
        if (h && canAccept(h, now)) higher.push(id);
      }
    }
    if (bid && higher.length) {
      if (bid.pendingChoice != null) throw new Error('buyer deciding');
      const deadline = Timestamp.fromMillis(now + 24 * HOUR);
      tx.update(listingRef, { acceptedOfferId: offerId, reservedFor: offer.buyerId, reservedUntil: deadline });
      tx.update(doc(db, 'bids', bid.id), { pendingChoice: { listingId, offerId, deadline } });
      const [n, d] = note(db, offer.buyerId, 'chooseCar', 'Yours if you want it', 'You have 24 hours.', listingId);
      tx.set(n, d);
      return null;
    }
    tx.update(listingRef, { status: 'sold', acceptedOfferId: offerId, soldAt: serverTimestamp() });
    tx.update(offerRef, { status: 'accepted' });
    for (const o of others.docs) {
      if (o.id !== offerId) tx.update(o.ref, { status: 'declined' });
    }
    if (bid) tx.update(doc(db, 'bids', bid.id), { status: 'won', wonListingId: listingId, pendingChoice: null });
    const [n, d] = note(db, offer.buyerId, 'won', 'You won the Honda City', 'Payment and handover next.', listingId);
    tx.set(n, d);
    return bid;
  });
  if (wonBid) {
    for (const id of wonBid.listingIds) {
      if (id !== listingId) await withdrawBuyerOffers(db, id, wonBid.buyerId);
    }
  }
}

export async function withdrawBuyerOffers(db, listingId, buyerId) {
  const listingRef = doc(db, 'listings', listingId);
  const all = await getDocs(collection(db, 'listings', listingId, 'offers'));
  const mine = all.docs
    .filter((d) => d.data().buyerId === buyerId && d.data().status !== 'withdrawn')
    .map((d) => d.ref);
  const rivals = all.docs
    .filter((d) => d.data().buyerId !== buyerId)
    .map((d) => ({ id: d.id, ...d.data() }))
    .sort((a, b) => b.amount - a.amount);
  await runTransaction(db, async (tx) => {
    const l = (await tx.get(listingRef)).data();
    let next = null;
    for (const r of rivals) {
      if ((r.window ?? 1) !== (l.windowNumber ?? 1)) continue;
      const fresh = (await tx.get(doc(db, 'listings', listingId, 'offers', r.id))).data();
      if (fresh?.status === 'pending') {
        next = r;
        break;
      }
    }
    for (const ref of mine) tx.update(ref, { status: 'withdrawn' });
    if (l.topBidderId === buyerId) {
      tx.update(listingRef, {
        highestBid: next?.amount ?? null,
        topBidderId: next?.buyerId ?? null,
        topOfferId: next?.id ?? null,
      });
    }
  });
}

// The 24-hour choice

export async function choose(db, { bidId, buyerId, take }) {
  const bidRef = doc(db, 'bids', bidId);
  const bid = await runTransaction(db, async (tx) => {
    const bid = (await tx.get(bidRef)).data();
    const choice = bid.pendingChoice;
    const listingRef = doc(db, 'listings', choice.listingId);
    const l = (await tx.get(listingRef)).data();
    const offerRef = doc(db, 'listings', choice.listingId, 'offers', choice.offerId);
    if (take) {
      tx.update(listingRef, { status: 'sold', reservedFor: null, reservedUntil: null, soldAt: serverTimestamp() });
      tx.update(offerRef, { status: 'accepted' });
      tx.update(bidRef, { status: 'won', wonListingId: choice.listingId, pendingChoice: null });
      const [n, d] = note(db, l.sellerId, 'buyerChose', 'The buyer confirmed', 'Handover next.', choice.listingId);
      tx.set(n, d);
    } else {
      tx.update(listingRef, { acceptedOfferId: null, reservedFor: null, reservedUntil: null });
      tx.update(offerRef, { status: 'withdrawn' });
      tx.update(bidRef, {
        pendingChoice: null,
        listingIds: bid.listingIds.filter((id) => id !== choice.listingId),
      });
      const [n, d] = note(db, l.sellerId, 'buyerChose', 'The buyer is waiting', 'Accept the next offer.', choice.listingId);
      tx.set(n, d);
    }
    return bid;
  });
  const choice = bid.pendingChoice;
  if (take) {
    for (const id of bid.listingIds) {
      if (id !== choice.listingId) await withdrawBuyerOffers(db, id, buyerId);
    }
  } else {
    await withdrawBuyerOffers(db, choice.listingId, buyerId);
  }
}

// Settling when My offers opens

export async function settle(db, { bidId, buyerId }) {
  const bidRef = doc(db, 'bids', bidId);
  const bid = (await getDoc(bidRef)).data();
  if (bid.status !== 'active') return;
  if (bid.pendingChoice) {
    if (Date.now() >= bid.pendingChoice.deadline.toMillis()) {
      await choose(db, { bidId, buyerId, take: true });
    }
    return;
  }
  const finished = [];
  for (const id of bid.listingIds) {
    const l = (await getDoc(doc(db, 'listings', id))).data();
    if (!l || !inPlay(l)) finished.push(id);
  }
  if (!finished.length) return;
  const walletRef = doc(db, 'wallets', buyerId);
  await runTransaction(db, async (tx) => {
    const current = (await tx.get(bidRef)).data();
    const left = current.listingIds.filter((id) => !finished.includes(id));
    if (left.length) {
      tx.update(bidRef, { listingIds: left });
      return;
    }
    const w = (await tx.get(walletRef)).data();
    tx.set(walletRef, { balance: w.balance + current.deposit, held: w.held - current.deposit, ref: bidId });
    tx.update(bidRef, { status: 'released' });
    const [n, d] = note(db, buyerId, 'depositReleased', 'Deposit back', 'Bidding ended.');
    tx.set(n, d);
  });
}

// After winning

export function finishWon(db, { bidId, buyerId, backOut }) {
  const bidRef = doc(db, 'bids', bidId);
  const walletRef = doc(db, 'wallets', buyerId);
  return runTransaction(db, async (tx) => {
    const bid = (await tx.get(bidRef)).data();
    const carId = bid.wonListingId ?? bid.pendingChoice.listingId;
    const listingRef = doc(db, 'listings', carId);
    const l = (await tx.get(listingRef)).data();
    const w = (await tx.get(walletRef)).data();
    tx.set(walletRef, { balance: w.balance, held: w.held - bid.deposit, ref: bidId });
    if (!backOut) {
      tx.update(bidRef, { status: 'completed', wonListingId: carId, pendingChoice: null });
      return;
    }
    const toSeller = Math.round(bid.deposit * 0.7);
    tx.set(doc(db, 'wallets', l.sellerId), { balance: increment(toSeller), ref: bidId }, { merge: true });
    tx.update(bidRef, { status: 'forfeited', wonListingId: carId, pendingChoice: null });
    tx.update(listingRef, {
      status: 'live',
      acceptedOfferId: null,
      reservedFor: null,
      reservedUntil: null,
      highestBid: null,
      topBidderId: null,
      topOfferId: null,
    });
    const [n, d] = note(db, l.sellerId, 'sold', 'The buyer backed out', 'Part of the deposit is yours.', carId);
    tx.set(n, d);
  });
}

// Activity

export function markRead(db, uid, id) {
  return updateDoc(doc(db, 'users', uid, 'activity', id), { read: true });
}

// Management

export function addInspector(db, uid, managerId, extra = {}) {
  return setDoc(doc(db, 'users', uid), {
    email: `${uid}@bidcar.test`,
    name: 'New Inspector',
    role: 'inspector',
    createdAt: serverTimestamp(),
    mustChangePassword: true,
    createdBy: managerId,
    ...extra,
  });
}

// Deactivating an inspector also puts their open cars back in the queue.
export async function setSuspended(db, uid, suspended, reason = null) {
  const batch = writeBatch(db).update(doc(db, 'users', uid), {
    suspended,
    suspendedReason: suspended ? reason : null,
  });
  if (suspended) {
    const held = await getDocs(
      query(collection(db, 'inspectionRequests'), where('inspectorId', '==', uid)),
    );
    for (const d of held.docs) {
      if (d.data().status !== 'published') {
        batch.update(d.ref, { status: 'pending', inspectorId: null, inspectorName: null });
      }
    }
  }
  await batch.commit();
}

export function assign(db, requestId, inspectorId, inspectorName) {
  const ref = doc(db, 'inspectionRequests', requestId);
  return runTransaction(db, async (tx) => {
    const r = (await tx.get(ref)).data();
    if (r.status === 'published') throw new Error('published');
    tx.update(ref, { status: 'pending', inspectorId, inspectorName });
  });
}

export function takeDown(db, listingId, reason) {
  const ref = doc(db, 'listings', listingId);
  return runTransaction(db, async (tx) => {
    const l = (await tx.get(ref)).data();
    tx.update(ref, { status: 'withdrawn', takenDownReason: reason });
    const [n, d] = note(db, l.sellerId, 'takenDown', 'Your Honda City was taken down', reason, listingId);
    tx.set(n, d);
  });
}
