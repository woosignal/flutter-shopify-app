import '/config/storage_keys.dart';
import 'package:nylo_framework/nylo_framework.dart';

/// NotificationItem Model.

class NotificationItem extends Model {
  /// The collection [NyNotification] already reads and writes, so
  /// `saveToCollection()` lands in the same place.
  static StorageKey key = StorageKeysConfig.appNotifications;

  String? id;
  String? title;
  String? message;
  bool? hasRead;
  String? type;
  Map<String, dynamic>? meta;
  String? createdAt;

  NotificationItem(
      {this.title,
      this.message,
      this.id,
      this.type,
      this.meta,
      this.createdAt,
      this.hasRead = false})
      : super(key: key);

  NotificationItem.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        title = json['title'],
        type = json['type'],
        meta = json['meta'],
        message = json['message'],
        hasRead = json['has_read'],
        createdAt = json['created_at'],
        super(key: key);

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'meta': meta,
        'message': message,
        'has_read': hasRead,
        "created_at": createdAt
      };
}
