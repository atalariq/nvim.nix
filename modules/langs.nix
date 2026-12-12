{
  vim = {
    lsp.presets.vtsls.enable = true;

    languages = {
      typescript = {
        enable = true;
        lsp.servers = [ ];
      };
      tsx = {
        enable = true;
        lsp.servers = [ ];
      };
      python = {
        enable = true;
        format.type = [ "ruff" ];
      };
      go = {
        enable = true;
        format = {
          enable = true;
          type = [
            "goimports"
            "gofumpt"
          ];
        };
      };
      rust.enable = true;
      clang.enable = true;
      php.enable = true;
      vue.enable = true;
      sql.enable = true;
    };
  };
}
