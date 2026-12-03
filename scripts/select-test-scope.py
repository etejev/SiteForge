#!/usr/bin/env python3
"""Select conservative XCTest coverage for the repository's changed files.

This helper only narrows local feedback. The authoritative ``./sf verify``
command always executes the full unit and UI test suite.
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


QUICK_SELECTORS = (
    "SiteForgeTests/AppMetadataTests",
    "SiteForgeTests/ArchitectureBoundaryTests",
)

SOURCE_TESTS = {
    "DecorativeEffects.swift": ("TransformModelTests", "CanvasRendererTests"),
    "DecorativeEffectsInspector.swift": ("CanvasTextRenderingTests", "SiteForgeLaunchTests"),
    "FastStyleControls.swift": ("CanvasTextRenderingTests", "InsertionModelTests", "SiteForgeLaunchTests"),
    "FooterContent.swift": ("TransformModelTests", "ProjectResourceTests", "SiteForgeLaunchTests"),
    "CanvasRendererCore.swift": ("CanvasRendererTests", "SelectionModelTests", "SiteChromeTests"),
    "CanvasViewport.swift": ("CanvasViewportTests", "CanvasRendererTests"),
    "CommandKernel.swift": ("CommandKernelTests", "InsertionModelTests", "SiteChromeTests", "PersistedHistoryTests"),
    "ContentView.swift": ("ArchitectureBoundaryTests", "SiteForgeLaunchTests"),
    "DocumentLifecycle.swift": (
        "DocumentLifecycleTests",
        "DocumentLifecycleRaceTests",
    ),
    "DocumentModel.swift": (
        "CommandKernelTests",
        "BlankProjectTests",
        "InsertionModelTests",
        "SiteChromeTests",
        "PersistedHistoryTests",
        "ClipboardTransferTests",
    ),
    "StrictDecoding.swift": (
        "CommandKernelTests",
        "ProjectPackageTests",
        "PersistedHistoryTests",
    ),
    "FileAccessBoundary.swift": (
        "FileAccessBoundaryTests",
        "DocumentLifecycleTests",
    ),
    "IdentityBoundFileSystem.swift": (
        "IdentityBoundFileSystemTests",
        "ProjectPackageTests",
    ),
    "InsertionModel.swift": (
        "InsertionModelTests",
        "CommandKernelTests",
        "SelectionModelTests",
        "CanvasRendererTests",
        "LayoutEngineTests",
        "SiteForgeLaunchTests/testProductNavigatorProvidesTruthfulElementsAssetsAndComponentsDestinations",
    ),
    "LaunchExperience.swift": ("LaunchExperienceTests", "SiteForgeLaunchTests"),
    "LayoutEngine.swift": ("LayoutEngineTests", "CanvasRendererTests"),
    "PersistedHistory.swift": (
        "PersistedHistoryTests",
        "DocumentLifecycleTests",
        "InsertionModelTests",
    ),
    "ProjectPackage.swift": (
        "ProjectPackageTests",
        "PersistedHistoryTests",
        "ProjectResourceTests",
        "DocumentLifecycleTests",
    ),
    "ProjectResources.swift": ("ProjectResourceTests", "ProjectPackageTests"),
    "SelectionModel.swift": (
        "SelectionModelTests",
        "CanvasRendererTests",
        "SiteForgeLaunchTests",
    ),
    "SiteForgeApp.swift": ("ArchitectureBoundaryTests", "SiteForgeLaunchTests"),
    "WorkspaceMaterialPolicy.swift": (
        "WorkspaceMaterialPolicyTests/testGenericAndConstrainedUITestPresentationPoliciesAreIsolated",
        "SiteForgeLaunchTests/testApplicationLaunchesCompleteNativeShellAtPracticalMinimumSize",
    ),
    "WorkspaceSceneComposition.swift": (
        "ArchitectureBoundaryTests",
        "SiteForgeLaunchTests",
    ),
    "WorkspaceShellModel.swift": (
        "CommandKernelTests",
        "SelectionModelTests",
        "InsertionModelTests",
        "WorkspaceCommandRegistryTests",
        "NavigatorOutlineTests",
        "SiteChromeTests",
        "SiteForgeLaunchTests/testProductNavigatorProvidesTruthfulElementsAssetsAndComponentsDestinations",
    ),
    "WorkspaceShellView.swift": (
        "WorkspaceMaterialPolicyTests",
        "SelectionModelTests",
        "InsertionModelTests",
        "CanvasTextRenderingTests",
        "WorkspaceCommandRegistryTests",
        "NavigatorOutlineTests",
        "SiteForgeLaunchTests/testProductNavigatorProvidesTruthfulElementsAssetsAndComponentsDestinations",
    ),
    # Review R17-F7: files added on 2026-12-01 (lane Q).
    "AssetImportSheet.swift": ("AssetImportStagingTests", "SiteForgeLaunchTests"),
    "AssetImportStaging.swift": ("AssetImportStagingTests", "ProjectResourceTests"),
    "CollectionExport.swift": ("LaunchExperienceTests", "PersistedHistoryTests"),
    "ComponentOverridePaths.swift": ("CommandKernelTests", "TransformModelTests", "ClipboardTransferTests"),
    "EditingGraph.swift": ("SiteChromeTests",),
    "InspectorScope.swift": ("InspectorScopeSectionTests", "SiteChromeTests", "SiteForgeLaunchTests"),
    "InspectorSection.swift": ("InspectorScopeSectionTests", "SiteForgeLaunchTests"),
    "NavigatorOutline.swift": ("NavigatorOutlineTests", "SiteForgeLaunchTests"),
    "NavigatorOutlineViews.swift": ("NavigatorOutlineTests", "SiteForgeLaunchTests"),
    "PageInspectorView.swift": ("InspectorScopeSectionTests", "TransformModelTests", "SiteForgeLaunchTests"),
    "RenderedComparison.swift": ("RenderedDiffTests",),
    "SiteChrome.swift": ("SiteChromeTests", "CommandKernelTests"),
    "SiteChromeCommands.swift": ("SiteChromeTests",),
    "SiteChromeInspectorSection.swift": ("SiteChromeTests", "SiteForgeLaunchTests"),
    "SiteChromeProjection.swift": ("SiteChromeTests",),
    "SiteChromeSheets.swift": ("SiteChromeTests", "SiteForgeLaunchTests"),
    "SiteValueFormatting.swift": ("BlankProjectTests",),
    "WorkspaceCommandRegistry.swift": ("WorkspaceCommandRegistryTests", "SiteForgeLaunchTests"),
}

TEST_SUITES_BY_FILE = {
    "Tests/SiteForgeTests/WorkspaceMaterialPolicyTests.swift": (
        "WorkspaceMaterialPolicyTests", "InspectorScopeSectionTests",
    ),
}
TEST_FILE_BY_SUITE = {
    suite: path for path, suites in TEST_SUITES_BY_FILE.items() for suite in suites
}

FULL_SUITE_PREFIXES = (
    ".github/workflows/",
    "SiteForge.xcodeproj/",
)

IGNORED_PREFIXES = (
    "docs/",
)

IGNORED_FILES = {
    ".gitignore",
    "AGENTS.md",
    "README.md",
}


def selector_for_test_path(path: str) -> str | None:
    parts = Path(path).parts
    if len(parts) != 3 or parts[0] != "Tests":
        return None
    stem = Path(path).stem
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", stem):
        return None
    if parts[1] == "SiteForgeTests" and stem.endswith("Tests"):
        return f"SiteForgeTests/{stem}"
    if parts[1] == "SiteForgeUITests" and stem.endswith("Tests"):
        return f"SiteForgeUITests/{stem}"
    return None


def select_for_paths(paths: list[str], root: Path | None = None) -> tuple[str, ...] | None:
    """Return requested coverage hints, or None for an unresolved scope.

    Root-aware callers reject missing test files. Built enumeration, rather
    than Swift parsing or an old inventory, resolves executable methods.
    """
    selectors: set[str] = set()
    relevant_path_seen = False

    for path in sorted(set(paths)):
        if path in IGNORED_FILES or path.startswith(IGNORED_PREFIXES):
            continue

        relevant_path_seen = True
        if path == "SiteForge.xcodeproj/project.pbxproj" or path.startswith(
            FULL_SUITE_PREFIXES
        ):
            return None

        direct_selector = selector_for_test_path(path)
        if direct_selector:
            if root is not None and not (root / path).is_file():
                return None
            target, suite = direct_selector.split("/", 1)
            selectors.update(f"{target}/{name}" for name in TEST_SUITES_BY_FILE.get(path, (suite,)))
            continue

        if path.startswith("SiteForge/") and path.endswith(".swift"):
            test_names = SOURCE_TESTS.get(Path(path).name)
            if test_names is None:
                return None
            for test_name in test_names:
                target = (
                    "SiteForgeUITests"
                    if test_name.startswith("SiteForgeLaunchTests")
                    else "SiteForgeTests"
                )
                suite = test_name.split("/")[0]
                test_path = TEST_FILE_BY_SUITE.get(suite, f"Tests/{target}/{suite}.swift")
                if root is not None and not (root / test_path).is_file():
                    return None
                selectors.add(f"{target}/{test_name}")
            continue

        if path in {"SiteForge/Info.plist", "SiteForge/SiteForge.entitlements"}:
            selectors.update(QUICK_SELECTORS)
            continue

        # Unknown inputs require an explicit owner choice; never silently widen
        # a local affected-scope request to the complete suite.
        if path == "sf" or path.startswith("scripts/") or path.startswith("Tests/"):
            return None

        # Unknown source/configuration changes also require the complete suite.
        return None

    if not relevant_path_seen or not selectors:
        return QUICK_SELECTORS
    return tuple(sorted(selectors))


def git_lines(root: Path, *arguments: str) -> list[str]:
    result = subprocess.run(
        ("git", *arguments),
        cwd=root,
        check=True,
        capture_output=True,
    )
    return [os.fsdecode(path) for path in result.stdout.split(b"\0") if path]


def changed_paths(root: Path, base: str) -> list[str]:
    paths: set[str] = set()
    base_exists = subprocess.run(
        ("git", "rev-parse", "--verify", "--quiet", f"{base}^{{commit}}"),
        cwd=root,
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    ).returncode == 0

    if base_exists:
        paths.update(
            git_lines(
                root,
                "diff",
                "--name-only", "-z", "--no-renames",
                "--diff-filter=ACDMRTUXB",
                f"{base}...HEAD",
            )
        )
    paths.update(
        git_lines(root, "diff", "--name-only", "-z", "--no-renames", "--diff-filter=ACDMRTUXB")
    )
    paths.update(
        git_lines(
            root,
            "diff",
            "--cached",
            "--name-only", "-z", "--no-renames",
            "--diff-filter=ACDMRTUXB",
        )
    )
    paths.update(git_lines(root, "ls-files", "-z", "--others", "--exclude-standard"))
    return sorted(paths)


class SelectionTests(unittest.TestCase):
    def test_document_change_maps_to_dependent_unit_suites(self) -> None:
        self.assertEqual(
            select_for_paths(["SiteForge/DocumentLifecycle.swift"]),
            (
                "SiteForgeTests/DocumentLifecycleRaceTests",
                "SiteForgeTests/DocumentLifecycleTests",
            ),
        )

    def test_ui_source_includes_unit_and_ui_coverage(self) -> None:
        self.assertEqual(
            select_for_paths(["SiteForge/LaunchExperience.swift"]),
            (
                "SiteForgeTests/LaunchExperienceTests",
                "SiteForgeUITests/SiteForgeLaunchTests",
            ),
        )

    def test_changed_test_file_runs_its_test_class(self) -> None:
        self.assertEqual(
            select_for_paths(
                ["Tests/SiteForgeTests/ProjectPackageTests.swift"]
            ),
            ("SiteForgeTests/ProjectPackageTests",),
        )

    def test_docs_only_and_no_change_use_smoke_coverage(self) -> None:
        self.assertEqual(select_for_paths(["docs/CHANGELOG.md"]), QUICK_SELECTORS)
        self.assertEqual(select_for_paths([]), QUICK_SELECTORS)

    def test_files_added_on_dec_1_map_to_their_suites(self) -> None:
        self.assertEqual(
            select_for_paths(["SiteForge/SiteChromeCommands.swift"]),
            ("SiteForgeTests/SiteChromeTests",),
        )
        self.assertIn(
            "SiteForgeTests/SiteChromeTests",
            select_for_paths(["SiteForge/DocumentModel.swift"]),
        )
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            material = "Tests/SiteForgeTests/WorkspaceMaterialPolicyTests.swift"
            for path in (material, "Tests/SiteForgeUITests/SiteForgeLaunchTests.swift"):
                (root / path).parent.mkdir(parents=True)
                (root / path).touch()
            self.assertEqual(
                select_for_paths(["SiteForge/InspectorSection.swift"], root),
                ("SiteForgeTests/InspectorScopeSectionTests", "SiteForgeUITests/SiteForgeLaunchTests"),
            )
            self.assertEqual(
                select_for_paths([material], root),
                ("SiteForgeTests/InspectorScopeSectionTests", "SiteForgeTests/WorkspaceMaterialPolicyTests"),
            )

    def test_unknown_source_or_project_change_escalates_to_full(self) -> None:
        self.assertIsNone(select_for_paths(["SiteForge/FutureFeature.swift"]))
        self.assertIsNone(
            select_for_paths(["SiteForge.xcodeproj/project.pbxproj"])
        )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(SelectionTests)
        result = unittest.TextTestRunner(verbosity=1).run(suite)
        return 0 if result.wasSuccessful() else 1

    selection = select_for_paths(changed_paths(args.root.resolve(), args.base), args.root.resolve())
    if selection is None:
        print("FULL")
    else:
        print(*selection, sep="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
