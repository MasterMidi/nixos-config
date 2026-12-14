{ pkgs, ... }:
{
  programs.yazi = {
    enable = true;
    enableBashIntegration = true;
    shellWrapperName = "y";

    extraPackages = with pkgs; [
      ffmpegthumbnailer
      poppler-utils
      imagemagick
      file
      p7zip
    ];

    settings = {
      manager = {
        show_hidden = false;
        sort_by = "natural";
        sort_dir_first = true;
      };
      preview = {
        image_quality = 90;
      };
      plugin.prepend-previewers = builtins.attrValues {
        markdown-preview = {
          url = "*.md";
          run = "piper -- CLICOLOR_FORCE=1 ${pkgs.lib.getExe pkgs.glow} -w=\$w -s=dark";
        };
      };
    };
    plugins = {
      piper = pkgs.yaziPlugins.piper;
    };
  };
}
