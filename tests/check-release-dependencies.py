import json
import os
import re
import sys
from pathlib import Path
from xml.etree import ElementTree

publication = Path(sys.argv[1])
kotlin_group = "org.jetbrains.kotlin"


def is_runtime_stdlib(dependency):
    if dependency["group"] != kotlin_group or dependency["module"] != "kotlin-stdlib":
        return False
    selector = dependency.get("thirdPartyCompatibility", {}).get("artifactSelector")
    return selector is None or (
        selector.get("name") == "kotlin-stdlib"
        and selector.get("type") == "jar"
        and selector.get("extension", "jar") == "jar"
        and not selector.get("classifier")
    )


pom = ElementTree.parse(publication / "pom-default.xml")
namespace = {"m": "http://maven.apache.org/POM/4.0.0"}
pom_dependencies = {
    (
        dependency.findtext("m:artifactId", default="", namespaces=namespace).strip(),
        dependency.findtext("m:scope", default="compile", namespaces=namespace).strip(),
        dependency.findtext("m:optional", default="false", namespaces=namespace).strip().lower(),
        dependency.findtext("m:type", default="jar", namespaces=namespace).strip(),
        dependency.findtext("m:classifier", default="", namespaces=namespace).strip(),
    )
    for dependency in pom.findall("m:dependencies/m:dependency", namespace)
    if dependency.findtext("m:groupId", default="", namespaces=namespace).strip() == kotlin_group
}

metadata = json.loads((publication / "module.json").read_text())
pom_version = pom.findtext("m:version", namespaces=namespace)
module_version = metadata["component"]["version"]
expected_version = os.environ.get("EXPECTED_RELEASE_VERSION")
if expected_version:
    number = r"(?:0|[1-9][0-9]*)"
    if not re.fullmatch(rf"{number}\.{number}\.{number}", expected_version):
        raise SystemExit(f"Invalid release tag {expected_version!r}: expected MAJOR.MINOR.PATCH without leading zeros")
    for source, version in (("POM", pom_version), ("Gradle module metadata", module_version)):
        if version != expected_version:
            raise SystemExit(f"{source} version {version!r} does not match tag {expected_version!r}")
elif not pom_version or module_version != pom_version:
    raise SystemExit(f"Gradle module metadata version {module_version!r} does not match POM version {pom_version!r}")

module_dependencies = {
    dependency["module"]
    for variant in metadata["variants"]
    for dependency in variant.get("dependencies", [])
    if dependency["group"] == kotlin_group
}
runtime_variants = [
    variant
    for variant in metadata["variants"]
    if variant["attributes"].get("org.gradle.usage") == "java-runtime"
    and variant["attributes"].get("org.gradle.category") != "documentation"
]

pom_artifacts = {artifact for artifact, *_ in pom_dependencies}
for source, dependencies in (("POM", pom_artifacts), ("Gradle module metadata", module_dependencies)):
    if "kotlin-reflect" in dependencies:
        raise SystemExit(f"{source} declares kotlin-reflect")

if not any(
    artifact == "kotlin-stdlib"
    and scope in ("compile", "runtime")
    and optional == "false"
    and artifact_type == "jar"
    and not classifier
    for artifact, scope, optional, artifact_type, classifier in pom_dependencies
):
    raise SystemExit("POM is missing non-optional kotlin-stdlib with compile or runtime scope")

if not runtime_variants:
    raise SystemExit("Gradle module metadata has no non-documentation java-runtime variants")

for variant in runtime_variants:
    if not any(is_runtime_stdlib(dependency) for dependency in variant.get("dependencies", [])):
        raise SystemExit(f"Gradle runtime variant {variant['name']!r} is missing kotlin-stdlib")
