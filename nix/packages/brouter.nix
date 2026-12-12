# BRouter: the offline bicycle router behind brouter.de, as the server jar and
# its stock profiles. Not in nixpkgs. Laid out the way QMapShack's local BRouter
# setup expects a BRouter directory (one brouter*.jar next to profiles2/), so
# share/brouter can be handed to it as-is. Routing data (segments4/*.rd5) is
# not part of this: upstream regenerates it weekly.
{
	stdenvNoCC,
	lib,
	fetchzip,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
	pname = "brouter";
	version = "1.7.10";

	src = fetchzip {
		url = "https://github.com/abrensch/brouter/releases/download/v${finalAttrs.version}/brouter-${finalAttrs.version}.zip";
		hash = "sha256-zGvyTU1DOGdXGSEzohDc1qvuSsgAYWCRY9B6sZWQz4k=";
		stripRoot = false;
	};

	dontBuild = true;

	installPhase = ''
		runHook preInstall
		cd brouter-${finalAttrs.version}
		install -Dm644 brouter-${finalAttrs.version}-all.jar $out/share/brouter/brouter.jar
		cp -r profiles2 $out/share/brouter/profiles2
		runHook postInstall
	'';

	meta = {
		description = "Configurable OSM offline router with elevation awareness";
		homepage = "https://brouter.de";
		license = lib.licenses.mit;
		sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
		platforms = lib.platforms.all;
	};
})
