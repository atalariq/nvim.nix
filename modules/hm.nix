# Home Manager module for the shared nvf kernel.
#
# Everything editor-behavioural lives here; a private host may override the
# runtime path, the palette and the language stacks. The module keeps nvf's
# `programs.nvf` namespace so other modules (for example a WakaTime plugin
# injector) can extend it.
{ nvf }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nvimNix;
  nvfPlugins = import ./plugins.nix {
    inherit pkgs;
    inherit (cfg) profile;
  };
  palettes = {
    gruvbox = {
      base00 = "#282828";
      base01 = "#3c3836";
      base02 = "#504945";
      base03 = "#665c54";
      base04 = "#bdae93";
      base05 = "#d5c4a1";
      base06 = "#ebdbb2";
      base07 = "#fbf1c7";
      base08 = "#fb4934";
      base09 = "#fe8019";
      base0A = "#fabd2f";
      base0B = "#b8bb26";
      base0C = "#8ec07c";
      base0D = "#83a598";
      base0E = "#d3869b";
      base0F = "#d65d0e";
    };
    everforest = {
      base00 = "#2d353b";
      base01 = "#343f44";
      base02 = "#3d484d";
      base03 = "#475258";
      base04 = "#7a8478";
      base05 = "#859289";
      base06 = "#9da9a0";
      base07 = "#d3c6aa";
      base08 = "#e67e80";
      base09 = "#e69875";
      base0A = "#dbbc7f";
      base0B = "#a7c080";
      base0C = "#83c092";
      base0D = "#7fbbb3";
      base0E = "#d699b6";
      base0F = "#e69875";
    };
    flexoki = {
      base00 = "#100f0f";
      base01 = "#1c1b1a";
      base02 = "#282726";
      base03 = "#343331";
      base04 = "#575653";
      base05 = "#878580";
      base06 = "#cecdc3";
      base07 = "#dad8ce";
      base08 = "#d14d41";
      base09 = "#da702c";
      base0A = "#d0a215";
      base0B = "#879a39";
      base0C = "#3aa99f";
      base0D = "#4385be";
      base0E = "#8b7ec8";
      base0F = "#ce5d97";
    };
  };
in
{
  imports = [ nvf.homeModules.nvf ];

  options.nvimNix = {
    enable = lib.mkEnableOption "the shared nvf editor configuration";
    profile = lib.mkOption {
      type = lib.types.enum [
        "full"
        "minimal"
      ];
      default = "minimal";
      description = ''
        "full" enables language servers, formatters, linters and the language
        modules. "minimal" keeps the editor self-contained on hosts that only
        have Nix: no toolchain beyond git, ripgrep, fd and fzf.
      '';
    };
    nerdFont = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use Nerd Font glyphs in Neovim.";
    };
    runtime = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Runtime tree. Null uses the copy shipped with this repository; a
        private host may point it at a live checkout to edit after/ftplugin,
        queries and snippets without a rebuild.
      '';
    };
    theme = lib.mkOption {
      type = lib.types.enum [
        "gruvbox"
        "everforest"
        "flexoki"
      ];
      default = "everforest";
      description = "Base16 palette used by the editor.";
    };
    palette = lib.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf lib.types.str);
      default = null;
      description = ''
        Optional base16 palette override, for example from Stylix. Must define
        base00 through base0F; takes precedence over `theme`.
      '';
    };
    stacks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Language stacks that enable the matching nvf language modules.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.nvf = {
      enable = true;
      # EDITOR, so `git commit` and every agent that edits $EDITOR land here.
      defaultEditor = true;
      settings.imports = [
        (import ./nvf.nix {
          runtime = if cfg.runtime != null then cfg.runtime else ./runtime;
          inherit (cfg) profile nerdFont;
        })
        nvfPlugins.module
        (import ./runtime-layer.nix {
          runtime = if cfg.runtime != null then cfg.runtime else ./runtime;
        })
      ]
      ++ lib.optionals (cfg.profile == "full") [
        (import ./langs.nix { inherit (cfg) stacks; })
      ];
      settings.vim.theme = {
        enable = true;
        name = "base16";
        base16-colors = if cfg.palette != null then cfg.palette else palettes.${cfg.theme};
      };
    };
    home.sessionVariables = {
      VISUAL = "nvim";
      GIT_EDITOR = "nvim";
    };
  };
}
