{
  description = "Script and create SQL Server objects quickly";

  inputs = { nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-25.11"; };

  outputs = { self, nixpkgs, flake-utils, ... }@inputs:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          system = system;
          config = { };
        };
        inherit (pkgs) buildDotnetModule callPackage lib stdenv;
        inherit (lib) fileset;

        dotnetCombined = with pkgs.dotnetCorePackages;
          combinePackages [ sdk_8_0 ];

        buildConfiguration = "Release";

        schemazen = pkgs.buildDotnetModule {
          pname = "schemazen";
          version = "1.4";
          src = fileset.toSource {
            root = ./.;
            fileset =
              fileset.unions [ ./SchemaZen.sln ./Console ./Library ./Test ];
          };
          /* dotnet / msbuild failing in a weird way? try any of...
             - adding `breakpointHook` to `nativeBuildInputs`, to explore the
               build environment & filesystem as it was at the time of failure
             - forcing the full log to be printed with `nix build`'s `-L` flag
             - following _the Build a stdenv package in nix-shell_ section of the manual:
               <https://github.com/NixOS/nixpkgs/blob/nixos-unstable/doc/stdenv/stdenv.chapter.md#building-a-stdenv-package-in-nix-shell-sec-building-stdenv-package-in-nix-shell>
          */
          nativeBuildInputs = with pkgs; [ ];
          dotnet-runtime = pkgs.dotnet-runtime;
          dotnet-sdk = dotnetCombined;
          dotnetRestoreFlags =
            [ "/property:Configuration=${buildConfiguration}" ];
          dotnetBuildFlags = [
            "/property:framework=net8.0"
            "/property:Configuration=${buildConfiguration}"
            "--disable-parallel"
            "/maxcpucount:1"
          ];
          executables = [ "SchemaZen" ];
          postFixup = ''
            ln -s $out/bin/SchemaZen $out/bin/schemazen
          '';
          projectFile = "./Console/Console.csproj";
          nugetDeps =
            # update/generate this with:
            # `just update-hashes`
            ./nuget-deps.json;
          buildType = buildConfiguration;
        };

        packages = { # used by `nix build`
          inherit schemazen;
          default = schemazen;
        };
      in {
        checks = packages; # check ~everything.
        devShells.default = # used by `nix develop`
          pkgs.mkShell {
            buildInputs = with pkgs; [
              dotnetCombined
              dotnetPackages.Nuget
              just
              nuget-to-json
            ];
          };

        inherit packages;
        apps = { # used by `nix run`
          default = {
            type = "app";
            program = "${schemazen}/bin/SchemaZen";
            meta.description = "Script and create SQL Server objects quickly.";
          };
        };
      });
}
