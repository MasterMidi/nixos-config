{
  storageBox = {
    sshPort = 23;

    subaccounts = {
      longhorn = {
        username = "u560578-sub1";
        fqdn = "u560578-sub1.your-storagebox.de";
        home = "longhorn";
        access = [
          "cifs"
          "webdav"
        ];
      };

      restic = {
        username = "u560578-sub2";
        fqdn = "u560578-sub2.your-storagebox.de";
        home = "restic";
        access = [ "sftp" ];
      };

      # Hand-saved backups (Wii NAND, ...).
      manual = {
        username = "u560578-sub3";
        fqdn = "u560578-sub3.your-storagebox.de";
        home = "manual-backup";
        access = [ "sftp" ];
      };
    };
  };
}
