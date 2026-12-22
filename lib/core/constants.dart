class Roles {
  static const superAdmin = 'superAdmin';
  static const orgAdmin = 'orgAdmin';
  static const assetManager = 'assetManager';
  static const employee = 'employee';

  static const all = [superAdmin, orgAdmin, assetManager, employee];
}

class Collections {
  static const users = 'users';
  static const organizations = 'organizations';
  static const members = 'members';
  static const invitations = 'invitations';
}

class CloudinaryConfig {
  static const cloudName = 'ftm3gjvl';
  static const uploadPreset = 'ams_unsigned';
}
