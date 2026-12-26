import QtQuick
import net.asivery.AppLoad 1.0

Rectangle {
    id: root
    anchors.fill: parent
    color: "white"

    // Must match backend/main.cpp
    readonly property int msgStatus: 1
    readonly property int msgZones: 2
    readonly property int msgTimezone: 3
    readonly property int msgKeyboard: 4
    readonly property int msgState: 100
    readonly property int msgError: 101
    readonly property int msgZoneList: 102
    readonly property int msgDone: 103

    // The script's status: {timezone, chosen, declaredTimezone, keyboard,
    // declaredKeyboard, keyboards: [{id, name}]}. A declared setting comes
    // from the tablet's configuration (reNix): the app only applies it
    property var setup: null
    property string error: ""
    property bool busy: false
    // All zones, and the region being browsed in the picker ("" for the
    // regions themselves), with its page
    property var zones: []
    property bool picking: false
    property string region: ""
    property int page: 0

    // The zone to have (declared, or chosen here before an OS update
    // replaced the root filesystem) isn't the system's
    readonly property bool needsRepair: setup !== null && setup.chosen !== ""
        && setup.chosen !== setup.timezone
    readonly property bool zoneDeclared: setup !== null && setup.declaredTimezone !== ""
    readonly property bool keyboardDeclared: setup !== null && setup.declaredKeyboard !== ""

    readonly property var regions: {
        const seen = []
        for (const zone of zones) {
            const r = zone.indexOf("/") < 0 ? zone : zone.split("/")[0]
            if (seen.indexOf(r) < 0) {
                seen.push(r)
            }
        }
        return seen
    }
    readonly property var regionZones: zones.filter(z => z === region || z.startsWith(region + "/"))
    readonly property int perPage: 24
    readonly property int pages: Math.max(1, Math.ceil(regionZones.length / perPage))

    function unloading() {
        backend.terminate()
    }

    function zoneLabel(zone) {
        const name = zone === region ? zone : zone.substring(region.length + 1)
        return name.replace(/_/g, " ").replace(/\//g, " / ")
    }

    function keyboardName(id) {
        if (!setup || id === "") {
            return "automatic"
        }
        for (const k of setup.keyboards) {
            if (k.id === id) {
                return k.name
            }
        }
        return id
    }

    AppLoad {
        id: backend
        applicationID: "locale-settings"
        onMessageReceived: (type, contents) => {
            if (type === root.msgState) {
                root.setup = JSON.parse(contents)
                root.busy = false
            } else if (type === root.msgError) {
                root.error = contents
                root.busy = false
            } else if (type === root.msgZoneList) {
                root.zones = contents.split("\n").filter(z => z !== "")
            } else if (type === root.msgDone) {
                root.error = ""
                if (contents === "timezone") {
                    // xochitl's JavaScript keeps the offset it read at start
                    Date.timeZoneUpdated()
                }
            }
        }
    }

    Component.onCompleted: backend.sendMessage(msgZones, "")

    function setTimezone(zone) {
        picking = false
        busy = true
        backend.sendMessage(msgTimezone, zone)
    }

    function setKeyboard(id) {
        busy = true
        backend.sendMessage(msgKeyboard, id === "" ? "auto" : id)
    }

    // The settings
    Column {
        visible: !root.picking
        anchors.fill: parent
        anchors.margins: 60
        spacing: 30

        Text {
            text: "Locale settings"
            font.pixelSize: 56
            font.bold: true
        }

        Text {
            text: "Time zone"
            font.pixelSize: 40
            font.bold: true
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 32
            text: root.setup === null ? "Reading the tablet's settings..." : root.setup.timezone.replace(/_/g, " ")
        }

        Text {
            visible: root.zoneDeclared
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 26
            color: "#555555"
            text: "Set in your configuration: " + (root.setup ? root.setup.declaredTimezone.replace(/_/g, " ") : "")
        }

        Text {
            visible: root.needsRepair
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 30
            font.bold: true
            text: root.zoneDeclared ? "Tap Set to apply it."
                : "An OS update reset the time zone to " + (root.setup ? root.setup.timezone : "")
                + ": tap Set " + (root.setup ? root.setup.chosen : "") + " again."
        }

        Row {
            spacing: 30
            ActionButton {
                visible: root.needsRepair
                enabled: !root.busy
                text: "Set " + (root.setup ? root.setup.chosen.replace(/_/g, " ") : "")
                    + (root.zoneDeclared ? "" : " again")
                onClicked: root.setTimezone(root.setup.chosen)
            }
            ActionButton {
                visible: !root.zoneDeclared
                enabled: !root.busy && root.zones.length > 0
                text: "Change"
                onClicked: {
                    root.region = ""
                    root.page = 0
                    root.picking = true
                }
            }
        }

        Item { width: 1; height: 20 }

        Text {
            text: "Keyboard layout"
            font.pixelSize: 40
            font.bold: true
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 26
            color: "#555555"
            text: (root.keyboardDeclared ? "Set in your configuration. " : "")
                + "For keyboards plugged in or paired, and the Type Folio. Automatic is the "
                + "Type Folio's language, or English (US). It applies the next time a keyboard connects."
        }

        Flow {
            width: parent.width
            spacing: 20
            Repeater {
                model: root.setup ? [{ id: "", name: "Automatic" }].concat(root.setup.keyboards) : []
                delegate: ChoiceButton {
                    required property var modelData
                    text: modelData.name
                    selected: root.setup.keyboard === modelData.id
                    enabled: !root.busy && !root.keyboardDeclared
                    onClicked: root.setKeyboard(modelData.id)
                }
            }
        }

        Text {
            visible: root.error !== ""
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 24
            text: "Error: " + root.error.replace(/\x1b\[[0-9;]*m/g, "")
        }
    }

    // The time zone picker: the regions, then a region's zones, by pages
    Column {
        visible: root.picking
        anchors.fill: parent
        anchors.margins: 60
        spacing: 30

        Text {
            text: root.region === "" ? "Choose a region" : root.region.replace(/_/g, " ")
            font.pixelSize: 48
            font.bold: true
        }

        Grid {
            id: grid
            width: parent.width
            columns: 2
            spacing: 20
            readonly property int cell: (width - spacing * (columns - 1)) / columns
            Repeater {
                model: root.region === "" ? root.regions
                    : root.regionZones.slice(root.page * root.perPage, (root.page + 1) * root.perPage)
                delegate: ChoiceButton {
                    required property var modelData
                    width: grid.cell
                    text: root.region === "" ? modelData.replace(/_/g, " ") : root.zoneLabel(modelData)
                    selected: root.setup !== null && (root.region === ""
                        ? root.setup.timezone === modelData || root.setup.timezone.startsWith(modelData + "/")
                        : root.setup.timezone === modelData)
                    onClicked: {
                        if (root.region !== "") {
                            root.setTimezone(modelData)
                        } else if (modelData.indexOf("/") < 0 && root.zones.indexOf(modelData) >= 0
                                   && !root.zones.some(z => z.startsWith(modelData + "/"))) {
                            root.setTimezone(modelData) // UTC
                        } else {
                            root.region = modelData
                            root.page = 0
                        }
                    }
                }
            }
        }

        Row {
            spacing: 20
            ChoiceButton {
                text: root.region === "" ? "Cancel" : "Back"
                onClicked: {
                    if (root.region === "") {
                        root.picking = false
                    } else {
                        root.region = ""
                    }
                }
            }
            ChoiceButton {
                visible: root.region !== "" && root.pages > 1
                enabled: root.page > 0
                text: "Previous"
                onClicked: root.page -= 1
            }
            ChoiceButton {
                visible: root.region !== "" && root.pages > 1
                enabled: root.page < root.pages - 1
                text: "Next (" + (root.page + 1) + "/" + root.pages + ")"
                onClicked: root.page += 1
            }
        }
    }
}
