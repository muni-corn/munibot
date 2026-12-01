{
  config,
  pkgs,
  ...
}:
let
  pname = "munibot";

  # runtime dependencies
  buildInputs = with pkgs; [
    libressl
    libmysqlclient
  ];

  # native build-time dependencies
  nativeBuildInputs = with pkgs; [
    clang
    glibc
    dioxus-cli
    pkg-config
  ];
in
{
  enterTest = ''
    cargo test
  '';

  env = {
    RUST_LOG = "error,munibot=debug,munibot_core=debug,munibot_discord=debug,munibot_twitch=debug";
    LIBCLANG_PATH = "${pkgs.libclang.lib}/lib";
  };

  languages.rust = {
    enable = true;
    channel = "nightly";
    mold.enable = true;
    # add wasm target for web gui
    targets = [ "wasm32-unknown-unknown" ];
    # embed rpath so dev binaries find dynamic libs without LD_LIBRARY_PATH
    rustflags = "-C link-args=-Wl,-rpath,${pkgs.lib.makeLibraryPath buildInputs}";
  };

  packages =
    with pkgs;
    [
      diesel-cli
      flyctl
    ]
    ++ buildInputs
    ++ nativeBuildInputs
    ++ (builtins.attrValues config.treefmt.config.build.programs);

  services.mysql = {
    enable = true;
    ensureUsers = [
      {
        name = "munibot";
        password = "sillylittlepassword";
        ensurePermissions."munibot.*" = "ALL PRIVILEGES";
      }
      {
        name = "munibot_test";
        password = "sillylittlepassword";
        ensurePermissions."`munibot\\_test\\_%`.*" = "ALL PRIVILEGES";
      }
    ];
    initialDatabases = [
      { name = "munibot"; }
      { name = "munibot_test"; }
    ];
  };

  outputs.default =
    let
      # dependencies are built once for the whole workspace, so every member
      # shares the same native inputs
      workspace = config.languages.rust.crane.importWorkspace ./. {
        inherit buildInputs nativeBuildInputs;

        # embed_migrations! reads the sql migrations at compile time
        extraPaths = [ "migrations" ];

        # required by bindgen (mysql, openssl build scripts)
        LIBCLANG_PATH = "${pkgs.libclang.lib}/lib";
      };
    in
    workspace.packages.${pname};
}
