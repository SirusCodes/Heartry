import 'package:equatable/equatable.dart';

import '../../models/sync_model/sync_models.dart';
import '../../services/auth_service.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthAccountSwitchRequired extends AuthState {
  const AuthAccountSwitchRequired({
    required this.previousUser,
    required this.pendingResult,
    required this.unsyncedPoemTitles,
    required this.unsyncedTemplateTitles,
  });

  final LastSignedInUser previousUser;
  final SyncLoginResult pendingResult;
  final List<String> unsyncedPoemTitles;
  final List<String> unsyncedTemplateTitles;

  @override
  List<Object?> get props => [previousUser, pendingResult, unsyncedPoemTitles, unsyncedTemplateTitles];
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated({
    required this.user,
    required this.accounts,
    required this.devices,
    required this.currentDeviceId,
  });

  final SyncUser user;
  final List<SyncAuthAccount> accounts;
  final List<SyncDevice> devices;
  final String currentDeviceId;

  AuthAuthenticated copyWith({
    SyncUser? user,
    List<SyncAuthAccount>? accounts,
    List<SyncDevice>? devices,
    String? currentDeviceId,
  }) => AuthAuthenticated(
    user: user ?? this.user,
    accounts: accounts ?? this.accounts,
    devices: devices ?? this.devices,
    currentDeviceId: currentDeviceId ?? this.currentDeviceId,
  );

  @override
  List<Object?> get props => [user, accounts, devices, currentDeviceId];
}

class AuthError extends AuthState {
  const AuthError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
