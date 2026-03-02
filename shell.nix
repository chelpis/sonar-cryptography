{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  buildInputs = with pkgs; [
    maven
    jdk17
  ];

  shellHook = ''
    echo "Sonar Cryptography Environment"
    echo "Maven version: $(mvn --version | head -n 1)"
    echo "Java version: $(java -version 2>&1 | head -n 1)"
  '';
}
