import 'availability.dart';
import 'service.dart';
import 'stylist.dart';

/// What the user has chosen so far while stepping through the booking flow.
///
/// The chosen time is a whole [AvailableSlot], not an `HH:MM` string. The
/// slot carries the instant the server offered, so the booking request sends
/// back exactly what availability returned — no reconstructing a timestamp
/// from a label and a date, which is where timezone bugs live.
class BookingDraft {
  const BookingDraft({this.service, this.stylist, this.date, this.slot});

  final Service? service;

  /// `null` means "anyone available" — a real choice, not a missing one.
  final Stylist? stylist;
  final DateTime? date;
  final AvailableSlot? slot;

  bool get hasService => service != null;

  bool get isComplete => service != null && slot != null;

  String get stylistLabel => stylist?.displayName ?? 'Anyone available';

  /// The same thing mid-sentence. Lowercasing [stylistLabel] worked for
  /// "anyone available" and mangled every actual name into "jabulile
  /// mashibini", so the two cases are written out separately.
  String get stylistSentence => stylist?.displayName ?? 'anyone available';

  BookingDraft copyWith({
    Service? service,
    Stylist? stylist,
    DateTime? date,
    AvailableSlot? slot,
    bool clearStylist = false,
    bool clearSlot = false,
  }) => BookingDraft(
    service: service ?? this.service,
    stylist: clearStylist ? null : (stylist ?? this.stylist),
    date: date ?? this.date,
    slot: clearSlot ? null : (slot ?? this.slot),
  );

  @override
  String toString() =>
      'BookingDraft(service: ${service?.name}, stylist: $stylistLabel, '
      'date: $date, slot: ${slot?.timeLabel})';
}
