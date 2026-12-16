{
  pkgs,
  config,
  ...
}:
{
  programs.mpv = {
    enable = true;

    scripts = with pkgs.mpvScripts; [
      mpris
      thumbfast
      autoload
      seekTo
      reload
      visualizer
      mpv-cheatsheet-ng
      webtorrent-mpv-hook
      uosc
    ];

    bindings = {
      WHEEL_UP = "add volume  2";
      WHEEL_DOWN = "add volume -2";
      "Ctrl+WHEEL_UP" = "add sub-scale  0.1";
      g = "add sub-scale -0.1";
      "[" = "add speed -0.25";
      "]" = "add speed  0.25";
      "Ctrl+[ " = "add speed -0.05";
      "Ctrl+]" = "add speed  0.05";
      "Ctrl+t" = "cycle ontop";
      "Ctrl+r" = "cycle-values video-rotate '90' '180' '270' '0'";
      "b" = "cycle-values deband 'yes' 'no'";
      "B" =
        "cycle-values deband-iterations '1' '2' '3'; cycle-values deband-threshold '35' '60' '100'; cycle-values deband-range '16' '20' '25'; cycle-values deband-grain '5' '24' '48'; show-text 'Deband: \${deband-iterations}:\${deband-threshold}:\${deband-range}:\${deband-grain}'";
      h = "cycle-values hr-seek 'default' 'yes'";
      x = "apply-profile hq; show-text 'Profile: HQ'";
      X = "apply-profile hq restore; show-text 'Profile: Default'";
      d = "vf del -1";
      "Shift+q" = "set save-position-on-quit no; quit; delete-watch-later-config";

      RIGHT = "no-osd seek  5";
      LEFT = "no-osd seek -5";

      "Shift+UP" = "seek  30";
      "Shift+DOWN" = "seek -30";

      "Ctrl+RIGHT" = "seek  10";
      "Ctrl+LEFT" = "seek -10";
      "Ctrl+UP" = "no-osd sub-seek  1";
      "Ctrl+DOWN" = "no-osd sub-seek -1";

      DEL = "script-binding modernx/visibility";
      "Shift+DEL" = "script-message-to modernx osc-visibility auto";
      c = "script-message-to crop start-crop";
      t = "script-message-to seek_to toggle-seeker";
      F2 = "cycle-values af 'lavfi=[loudnorm=I=-16:TP=-3:LRA=4]' 'lavfi=[dynaudnorm=f=75:g=25:p=0.55]'";
    };

    config = {

      osc = false;
      osd-font = builtins.head config.fonts.fontconfig.defaultFonts.monospace;
      osd-font-size = 30;
      osd-color = "#C0FFFFFF";

      border = false;
      keep-open = true;
      snap-window = true;
      autofit = "85%x85%";
      cursor-autohide = 1000;
      audio-pitch-correction = true;
      save-position-on-quit = true;
      watch-later-options-remove = "sub-pos";
      fullscreen = false;
      hwdec = "auto";

      alang = "eng";
      volume = 80;
      volume-max = 120;
      mute = false;
      audio-file-auto = "fuzzy";
      audio-channels = "stereo";

      sub-font = builtins.head config.fonts.fontconfig.defaultFonts.sansSerif;
      sub-bold = false;
      sub-font-size = 25;
      sub-blur = 1;
      sub-auto = "fuzzy";
      demuxer-mkv-subtitle-preroll = true;
      sub-margin-y = 5;
      stretch-image-subs-to-screen = true;
      slang = builtins.concatStringsSep "," [
        "eng"
        "en"
      ];
      sub-pos = 100;

      screenshot-template = "%X{~~desktop/}%F [%wH.%wM.%wS.%wT]";
      screenshot-format = "png";
      screenshot-tag-colorspace = true;
      screenshot-high-bit-depth = true;
      screenshot-png-compression = 5;

      msg-color = true;
      msg-module = true;
    };

    profiles = {
      lazy = {
        profile = "gpu-hq";
        vo = "gpu-next";
        hwdec = "auto-copy-safe";
        pause = true;
      };
    };

    scriptOpts = {
      osc = {

        fadeduration = 500;

        seekbarhandlesize = 1;

        tooltipborder = 0.5;

        unicodeminus = true;
      };

      console = {
        font = builtins.head config.fonts.fontconfig.defaultFonts.monospace;
        font_size = 18;
      };

      playlistmanager = {

        dynamic_binds = true;

        key_showplaylist = "SHIFT+ENTER";

        key_moveup = "UP";
        key_movedown = "DOWN";
        key_movepageup = "PGUP";
        key_movepagedown = "PGDWN";
        key_movebegin = "HOME";
        key_moveend = "END";
        key_selectfile = "RIGHT LEFT";
        key_unselectfile = "";
        key_playfile = "ENTER";
        key_removefile = "BS";
        key_closeplaylist = "ESC";

        key_sortplaylist = "CTRL+A";
        key_shuffleplaylist = "CTRL+L";
        key_reverseplaylist = "CTRL+R";
        key_loadfiles = "P";
        key_saveplaylist = "p";

        #example json=[{"ext":{"all":true},"rules":[{"_":" "}]},{"ext":{"mp4":true,"mkv":true},"rules":[{"^(.+)%..+$":"%1"},{"%s*[%[%(].-[%]%)]%s*":""},{"(%w)%.(%w)":"%1 %2"}]},{"protocol":{"http":true,"https":true},"rules":[{"^%a+://w*%.?":""}]}]

        filename_replace = "";

        loadfiles_filetypes = builtins.concatStringsSep "," [
          "jpg"
          "jpeg"
          "png"
          "tif"
          "tiff"
          "gif"
          "webp"
          "svg"
          "bmp"
          "mp3"
          "wav"
          "ogm"
          "flac"
          "m4a"
          "wma"
          "ogg"
          "opus"
          "mkv"
          "avi"
          "mp4"
          "ogv"
          "webm"
          "rmvb"
          "flv"
          "wmv"
          "mpeg"
          "mpg"
          "m4v"
          "3gp"
          "ivf"
        ];

        loadfiles_on_start = false;

        loadfiles_on_idle_start = false;

        loadfiles_always_append = false;

        sortplaylist_on_file_add = false;

        system = "auto";

        playlist_savepath = "./";

        save_playlist_on_file_end = false;

        show_playlist_on_fileload = 0;

        sync_cursor_on_load = true;

        loop_cursor = true;

        youtube_dl_executable = "yt-dlp";

        prefer_titles = "url";

        resolve_title_timeout = 15;

        playlist_display_timeout = 5;

        showamount = 16;

        scale_playlist_by_window = true;

        #read http://docs.aegisub.org/3.2/ASS_Tags/ for reference of tags

        style_ass_tags = "{\fs10\blur1}";

        text_padding_x = 10;
        text_padding_y = 30;

        set_title_stripped = false;
        title_prefix = "";
        title_suffix = " - mpv";

        slice_longfilenames = false;
        slice_longfilenames_amount = 70;

        playlist_header = "[%cursor/%plen]";

        #  use ass tags you need to reset them for every line (see https://github.com/jonniek/mpv-playlistmanager/issues/20)
        normal_file = "○ %name";
        hovered_file = "● %name";
        selected_file = "➔ %name";
        playing_file = "▷ %name";
        playing_hovered_file = "▶ %name";
        playing_selected_file = "➤ %name";

        playlist_sliced_prefix = "...";
        playlist_sliced_suffix = "...";

        display_osd_feedback = true;

        reset_cursor_on_close = true;
      };

      reload = {

        paused_for_cache_timer_enabled = true;

        paused_for_cache_timer_interval = 1;

        paused_for_cache_timer_timeout = 10;

        demuxer_cache_timer_enabled = true;

        demuxer_cache_timer_interval = 2;

        demuxer_cache_timer_timeout = 20;

        reload_eof_enabled = false;

        reload_key_binding = "F5";
      };

      ytdl_hook = {
        try_ytdl_first = true;
        exclude = "\"%.mp4$|%.webm$|%.mkv$|%.m3u8?$\"";
      };
    };
  };

}
