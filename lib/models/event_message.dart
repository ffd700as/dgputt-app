/// Represents a message sent by a TD to players in an event.
///
/// Stored at `_leagues/{leagueId}/events/{eventId}/_messages/{messageId}`
class EventMessage {
  final String id;
  final String title;
  final String body;
  final String senderUid;
  final int timestamp;

  const EventMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.senderUid,
    required this.timestamp,
  });

  /// Create from Firebase database value.
  factory EventMessage.fromFirebase(String id, dynamic value) {
    if (value == null || value is! Map) {
      return EventMessage(
        id: id,
        title: '',
        body: '',
        senderUid: '',
        timestamp: 0,
      );
    }
    return EventMessage(
      id: id,
      title: value['title'] ?? '',
      body: value['body'] ?? '',
      senderUid: value['senderUid'] ?? '',
      timestamp: value['timestamp'] ?? 0,
    );
  }

  /// Get the message date as DateTime.
  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestamp);

  /// Format the time as a readable string.
  String get formattedTime {
    final dt = dateTime;
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return '${dt.day}/${dt.month}/${dt.year}';
    }
  }
}
