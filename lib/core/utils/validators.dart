String? requiredField(String? value) =>
    (value == null || value.trim().isEmpty) ? 'Required' : null;
