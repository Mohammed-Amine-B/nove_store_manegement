class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.isActive,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.phone,
    this.note,
  });

  final int id;
  final String name;
  final String? phone;
  final String? note;
  final bool isActive;
  final int createdAtMs;
  final int updatedAtMs;
}

class CustomerInput {
  const CustomerInput({
    required this.name,
    this.phone,
    this.note,
    this.isActive = true,
  });

  final String name;
  final String? phone;
  final String? note;
  final bool isActive;

  String get trimmedName => name.trim();

  String? get normalizedPhone {
    final trimmedPhone = phone?.trim();
    if (trimmedPhone == null || trimmedPhone.isEmpty) {
      return null;
    }
    return trimmedPhone;
  }

  String? get normalizedNote {
    final trimmedNote = note?.trim();
    if (trimmedNote == null || trimmedNote.isEmpty) {
      return null;
    }
    return trimmedNote;
  }
}
