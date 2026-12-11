{ pkgs, ... }:

{
  programs.pi-coding-agent = {
    enable = true;

    extraPackages = with pkgs; [
      nodejs
      bun
      git
      ripgrep
      fd
      jq
    ];
  };
}
