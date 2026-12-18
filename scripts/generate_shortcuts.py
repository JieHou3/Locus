"""Generate unsigned Apple Shortcuts (.shortcut) binary plists for Locus."""

import os
import plistlib
from pathlib import Path
from typing import Any

OUTPUT_DIR = Path("dist-shortcuts")


def open_url_actions(url: str, uuid: str) -> list[dict[str, Any]]:
    """Build a URL + Open URL action pair for a Locus URL scheme."""
    return [
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.url",
            "WFWorkflowActionParameters": {
                "UUID": uuid,
                "WFURLActionURL": url,
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.openurl",
            "WFWorkflowActionParameters": {
                "WFInput": {
                    "Value": {
                        "OutputName": "URL",
                        "OutputUUID": uuid,
                        "Type": "ActionOutput",
                    },
                    "WFSerializationType": "WFTextTokenAttachment",
                }
            },
        },
    ]


def shortcut_envelope(
    actions: list[dict[str, Any]],
    import_questions: list[dict[str, Any]],
    glyph_number: int,
    start_color: int,
) -> dict[str, Any]:
    """Wrap workflow actions in a standard Apple Shortcuts plist dictionary."""
    return {
        "WFWorkflowActions": actions,
        "WFWorkflowClientVersion": "2700.0.4",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowIcon": {
            "WFWorkflowIconGlyphNumber": glyph_number,
            "WFWorkflowIconStartColor": start_color,
        },
        "WFWorkflowImportQuestions": import_questions,
        "WFWorkflowInputContentItemClasses": [
            "WFStringContentItem",
            "WFURLContentItem",
        ],
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowTypes": [],
    }


def build_start_shortcut() -> dict[str, Any]:
    """Build the One-Tap Start Locus shortcut workflow."""
    wifi_uuid = "11111111-1111-4111-8111-111111111111"
    if_group = "22222222-2222-4222-8222-222222222222"

    actions: list[dict[str, Any]] = [
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.vpn.set",
            "WFWorkflowActionParameters": {
                "WFVPNOperation": "Connect",
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.getwifi",
            "WFWorkflowActionParameters": {
                "UUID": wifi_uuid,
                "WFNetworkDetail": "Network Name",
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
            "WFWorkflowActionParameters": {
                "GroupingIdentifier": if_group,
                "WFCondition": 101,
                "WFControlFlowMode": 0,
                "WFInput": {
                    "Type": "Variable",
                    "Variable": {
                        "Value": {
                            "OutputName": "Network Name",
                            "OutputUUID": wifi_uuid,
                            "Type": "ActionOutput",
                        },
                        "WFSerializationType": "WFTextTokenAttachment",
                    },
                },
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.cellulardata.set",
            "WFWorkflowActionParameters": {
                "OnValue": False,
                "operation": "Turn",
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.delay",
            "WFWorkflowActionParameters": {
                "WFDelayTime": 1,
            },
        },
        *open_url_actions("locus://start", "33333333-3333-4333-8333-333333333333"),
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.delay",
            "WFWorkflowActionParameters": {
                "WFDelayTime": 4,
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.cellulardata.set",
            "WFWorkflowActionParameters": {
                "OnValue": True,
                "operation": "Turn",
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
            "WFWorkflowActionParameters": {
                "GroupingIdentifier": if_group,
                "WFControlFlowMode": 1,
            },
        },
        *open_url_actions("locus://start", "44444444-4444-4444-8444-444444444444"),
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.conditional",
            "WFWorkflowActionParameters": {
                "GroupingIdentifier": if_group,
                "WFControlFlowMode": 2,
            },
        },
    ]

    import_questions = [
        {
            "ActionIndex": 0,
            "Category": "Parameter",
            "ParameterKey": "WFVPN",
            "Text": "Select LocalDevVPN / 请选择 LocalDevVPN",
        }
    ]

    return shortcut_envelope(
        actions=actions,
        import_questions=import_questions,
        glyph_number=59511,
        start_color=4251333119,
    )


def build_stop_shortcut() -> dict[str, Any]:
    """Build the One-Tap Stop Locus shortcut workflow."""
    actions: list[dict[str, Any]] = [
        *open_url_actions("locus://stop", "55555555-5555-4555-8555-555555555555"),
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.delay",
            "WFWorkflowActionParameters": {
                "WFDelayTime": 1,
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.vpn.set",
            "WFWorkflowActionParameters": {
                "WFVPNOperation": "Disconnect",
            },
        },
    ]

    import_questions = [
        {
            "ActionIndex": 3,
            "Category": "Parameter",
            "ParameterKey": "WFVPN",
            "Text": "Select LocalDevVPN / 请选择 LocalDevVPN",
        }
    ]

    return shortcut_envelope(
        actions=actions,
        import_questions=import_questions,
        glyph_number=59493,
        start_color=4282601983,
    )


def write_binary_plist(path: Path, payload: dict[str, Any]) -> None:
    """Write a dictionary as an Apple binary property list file."""
    with path.open("wb") as fp:
        plistlib.dump(payload, fp, fmt=plistlib.FMT_BINARY)


def main() -> None:
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    start_path = OUTPUT_DIR / "Locus-Start.unsigned.shortcut"
    stop_path = OUTPUT_DIR / "Locus-Stop.unsigned.shortcut"

    write_binary_plist(start_path, build_start_shortcut())
    write_binary_plist(stop_path, build_stop_shortcut())

    print(f"Generated {start_path} ({start_path.stat().st_size} bytes)")
    print(f"Generated {stop_path} ({stop_path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
