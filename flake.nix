{
  description = "Example nix-darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    # home manager
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # mac app util
    mac-app-util.url = "github:hraban/mac-app-util";
  };

  outputs =
    inputs@{
      self,
      nix-darwin,
      nixpkgs,
      home-manager,
      mac-app-util,
    }:
    let
      configuration =
        { pkgs, lib, ... }:
        {
          nix.enable = true;
          # List packages installed in system profile. To search by name, run:
          # $ nix-env -qaP | grep wget
          environment.systemPackages = with pkgs; [ 
            vim
            gnumake
           ];

          # Determinate 環境下では使えません。コメントアウトしてください。
          nix = {
            settings = {
              experimental-features = "nix-command flakes";
              trusted-users = [
                "root"
                "kakiba"
              ];
              builders-use-substitutes = true;
              # 並列ビルド設定
              max-jobs = "auto";  # 利用可能なCPUコア数まで並列ビルド
              cores = 0;          # 各ビルドジョブが使用するコア数（0 = 自動）
              
              # Cachix 設定 (cartographer プロジェクト用)
              substituters = [
                "https://cache.nixos.org/"
                "https://kotto5.cachix.org"
              ];
              trusted-public-keys = [
                "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
                "kotto5.cachix.org-1:kIqTVHIxWyPkkiJ24ceZpS6JVvs2BE8GTIA48virk/s="
              ];
            };
            linux-builder = {
              enable = true;
              ephemeral = true;
              maxJobs = 4;
              config = {
                virtualisation = {
                  darwin-builder = {
                    diskSize = 40 * 1024;
                    memorySize = 8 * 1024;
                  };
                  cores = 6;
                };
              };
            };
          };

          # Enable alternative shell support in nix-darwin.
          # programs.fish.enable = true;

          # Set Git commit hash for darwin-version.
          system.configurationRevision = self.rev or self.dirtyRev or null;

          # Used for backwards compatibility, please read the changelog before changing.
          # $ darwin-rebuild changelog
          system.stateVersion = 6;

          # The platform the configuration will be used on.
          nixpkgs.hostPlatform = "aarch64-darwin";

          ## Darwin Configurations
          # Allow unfree packages
          nixpkgs.config.allowUnfreePredicate =
            pkg:
            builtins.elem (lib.getName pkg) [
              "claude-code"
            ];

          # Define the user for home-manager
          users.users.kakiba = {
            name = "kakiba";
            home = "/Users/kakiba";
            shell = pkgs.zsh;
          };
          # Set primary user for homebrew and other user-specific options
          system.primaryUser = "kakiba";
          # System defaults configuration
          system.defaults = {
            CustomSystemPreferences."com.apple.security"."com.apple.security.authorization.ignoreArd" = true;
          };
          security.pam.services.sudo_local.touchIdAuth = true;

          # Homebrew configuration
          homebrew = {
            enable = true;
            casks = [
              "blackhole-2ch"
              "antigravity"
            ];
          };
        };
    in
    {
      # Build darwin flake using:
      # $ darwin-rebuild build --flake .#MacBook-Air
      darwinConfigurations."MacBook-Air" = nix-darwin.lib.darwinSystem {
        modules = [
          configuration
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "backup";
            home-manager.users.kakiba = {
              imports = [
                ./home.nix
                mac-app-util.homeManagerModules.default
              ];
            };
          }
        ];
      };
    };
}
