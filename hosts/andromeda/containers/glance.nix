{
  config,
  lib,
  pkgs,
  ...
}:
let
  # https://github.com/glanceapp/glance/blob/main/docs/configuration.md
  glanceConfig = (pkgs.formats.yaml { }).generate "glance-home-config" {
    pages = [
      {
        name = "Home";

        columns = [
          {
            size = "small";
            widgets = [
              {
                type = "calendar";
                first-day-of-week = "monday";
              }
              {
                type = "rss";
                limit = 10;
                collapse-after = 3;
                cache = "12h";
                feeds = [
                  {
                    url = "https://selfh.st/rss/";
                    title = "selfh.st";
                    limit = 4;
                  }
                  {
                    url = "https://ciechanow.ski/atom.xml";
                  }
                  {
                    url = "https://www.joshwcomeau.com/rss.xml";
                    title = "Josh Comeau";
                  }
                  {
                    url = "https://samwho.dev/rss.xml";
                  }
                  {
                    url = "https://ishadeed.com/feed.xml";
                    title = "Ahmad Shadeed";
                  }
                ];
              }
              {
                type = "twitch-channels";
                channels = [
                  "theprimeagen"
                  "j_blow"
                  "piratesoftware"
                  "cohhcarnage"
                  "christitustech"
                  "EJ_SA"
                ];
              }
            ];
          }
          {
            size = "full";
            widgets = [
              {
                type = "group";
                widgets = [
                  {
                    type = "hacker-news";
                  }
                  {
                    type = "lobsters";
                  }
                ];
              }
              {
                type = "videos";
                channels = [
                  "UCXuqSBlHAE6Xw-yeJA0Tunw"
                  "UCR-DXc1voovS8nhAvccRZhg"
                  "UCsBjURrPoezykLs9EqgamOA"
                  "UCBJycsmduvYEL83R_U4JriQ"
                  "UCHnyfMqiRRG1u-2MsSQLbXA"
                ];
              }
              {
                type = "group";
                widgets = [
                  {
                    type = "reddit";
                    subreddit = "technology";
                    show-thumbnails = true;
                  }
                  {
                    type = "reddit";
                    subreddit = "selfhosted";
                    show-thumbnails = true;
                  }
                ];
              }
            ];
          }
          {
            size = "small";
            widgets = [
              {
                type = "weather";
                location = "London, United Kingdom";
                units = "metric";
                hour-format = "12h";

              }
              {
                type = "markets";

                symbol-link-template = "https://www.tradingview.com/symbols/{SYMBOL}/news";
                markets = [
                  {
                    symbol = "SPY";
                    name = "S&P 500";
                  }
                  {
                    symbol = "BTC-USD";
                    name = "Bitcoin";
                  }
                  {
                    symbol = "NVDA";
                    name = "NVIDIA";
                  }
                  {
                    symbol = "AAPL";
                    name = "Apple";
                  }
                  {
                    symbol = "MSFT";
                    name = "Microsoft";
                  }
                ];
              }
              {
                type = "releases";
                cache = "1d";
                # Without authentication the Github API allows for up to 60 requests per hour. You can create a

                repositories = [
                  "glanceapp/glance"
                  "go-gitea/gitea"
                  "immich-app/immich"
                  "syncthing/syncthing"
                ];
              }
            ];
          }
        ];
      }

    ];
  };
in
{
  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      glance = {
        image = "glanceapp/glance";

        networking = {
          networks = [ "default" ];
          aliases = [ "glance" ];
          ports = {
            webui = {
              host = 9123;
              internal = 8080;
            };
          };
        };
        volumes = [
          "/mnt/ssd/services/glance/config:/app/config"
          "${glanceConfig}:/app/config/glance.yml"
        ];
      };
    };
  };
}
