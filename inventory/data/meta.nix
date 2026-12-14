{
  timeZone = "Europe/Copenhagen";

  dnsResolvers = [
    "1.1.1.1"
    "1.0.0.1"
    "8.8.8.8"
  ];

  email = {
    personal = "home@michael-graversen.dk";
    work = "mgr@solita.dk";
    postmaster = {
      mgrlab = "postmaster@mgrlab.dk";
      personal = "postmaster@michael-graversen.dk";
    };
  };
}
