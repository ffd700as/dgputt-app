class DgpUser {
  String? uid;
  String? displayName;
  bool? isAdmin;
  bool? isTester;
  String? pdgaNumber;

  DgpUser({
    this.uid,
    this.displayName,
    this.isAdmin,
    this.isTester,
    this.pdgaNumber,
  });

  DgpUser.fromJson(Map json) {
    uid = json['uid'];
    displayName = json['displayName'];
    isAdmin = json['isAdmin'];
    isTester = json['isTester'];
    pdgaNumber = json['pdgaNumber'] ?? '';
  }

  DgpUser.toString() {
    'uid: $uid, displayName: $displayName, isAdmin: $isAdmin, isTester: $isTester';
  }
}
