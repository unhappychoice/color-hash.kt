#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
./gradlew :lib:generatePomFileForReleasePublication :lib:generateMetadataFileForReleasePublication

python3 - <<'PY'
import json
import os
from pathlib import Path
from xml.etree import ElementTree

publication = Path("lib/build/publications/release")
kotlin_group = "org.jetbrains.kotlin"

pom = ElementTree.parse(publication / "pom-default.xml")
namespace = {"m": "http://maven.apache.org/POM/4.0.0"}
pom_dependencies = {
    dependency.findtext("m:artifactId", namespaces=namespace)
    for dependency in pom.findall("m:dependencies/m:dependency", namespace)
    if dependency.findtext("m:groupId", namespaces=namespace) == kotlin_group
}

metadata = json.loads((publication / "module.json").read_text())
expected_version = os.environ.get("EXPECTED_RELEASE_VERSION")
if expected_version:
    for source, version in (
        ("POM", pom.findtext("m:version", namespaces=namespace)),
        ("Gradle module metadata", metadata["component"]["version"]),
    ):
        if version != expected_version:
            raise SystemExit(f"{source} version {version!r} does not match tag {expected_version!r}")

module_dependencies = {
    dependency["module"]
    for variant in metadata["variants"]
    for dependency in variant.get("dependencies", [])
    if dependency["group"] == kotlin_group
}
runtime_dependencies = {
    dependency["module"]
    for variant in metadata["variants"]
    if variant["attributes"].get("org.gradle.usage") == "java-runtime"
    for dependency in variant.get("dependencies", [])
    if dependency["group"] == kotlin_group
}

for source, dependencies in (("POM", pom_dependencies), ("Gradle module metadata", module_dependencies)):
    if "kotlin-reflect" in dependencies:
        raise SystemExit(f"{source} declares kotlin-reflect")

for source, dependencies in (("POM", pom_dependencies), ("Gradle runtime variants", runtime_dependencies)):
    if "kotlin-stdlib" not in dependencies:
        raise SystemExit(f"{source} is missing kotlin-stdlib")
PY
