//  ShopMax
//
//  Created by Anthony Gordon.
//  2025, WooSignal Ltd. All rights reserved.
//

//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

import '/config/storage_keys.dart';
import 'package:nylo_framework/nylo_framework.dart';

class User extends Model {
  /// Where a saved [User] lives. Deliberately the app's existing auth key, so
  /// `save()` writes where `authKey` / `syncedOnBoot` already read from.
  static StorageKey key = StorageKeysConfig.auth;

  String? userId;
  String? token;

  User() : super(key: key);
  User.fromUserAuthResponse({this.userId, this.token}) : super(key: key);

  @override
  Map<String, dynamic> toJson() => {"token": token, "user_id": userId};

  User.fromJson(dynamic data) : super(key: key) {
    token = data['token'];
    userId = data['user_id'];
  }
}
