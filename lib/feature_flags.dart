import 'bus/bus_repo.dart';

/// Switches you control from the server (dbo.Settings, no new APK needed).
/// Value '1' = shown, anything else (or not downloaded yet) = hidden.
///   App.ShowFood    Food & Hotels tile on the Home screen
///   App.ShowShops   Shops tile on the Home screen (hidden until this is '1')
///   App.ShowWallet  My Wallet card in Settings
bool get showFood => repo.settings['App.ShowFood'] == '1';
bool get showShops => repo.settings['App.ShowShops'] == '1';
bool get showWallet => repo.settings['App.ShowWallet'] == '1';
