import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "rafael.cleanmyomarchy"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool open: false
  property string tab: "junk"
  property var sizes: ({})
  property string orphanNames: ""
  property var ram: [0, 0]
  property var disk: [0, 0]
  property string profile: ""
  property bool gaming: false
  property var apps: []
  property string query: ""
  // Orphan sengaja tidak dicentang: menghapus paket perlu pilihan sadar
  property var picked: ({ cache: true, trash: true, yay: true, pacman: true, journal: true, orphans: false })
  property string status: ""
  readonly property bool busy: cleaner.running || gamer.running
  readonly property string script: Qt.resolvedUrl("clean.sh").toString().replace("file://", "")

  readonly property color fg: Commons.Color.popups.text
  readonly property color dim: Qt.alpha(fg, 0.6)

  readonly property var items: [
    { id: "cache", icon: "󰃨", title: "Cache aplikasi", note: "File cache yang tidak dipakai 7 hari" },
    { id: "trash", icon: "󰩹", title: "Tong sampah", note: "Dihapus permanen" },
    { id: "yay", icon: "󰏗", title: "Cache AUR (yay)", note: "Sumber dan hasil build" },
    { id: "pacman", icon: "󰆼", title: "Cache paket pacman", note: "Menyisakan 2 versi terakhir" },
    { id: "journal", icon: "󰦨", title: "Log sistem", note: "Dipangkas ke 100 MB" },
    { id: "orphans", icon: "󰘓", title: "Paket yatim", note: orphanNames || "Tidak ada" }
  ]
  readonly property real total: items.reduce(function(sum, i) { return sum + (picked[i.id] ? (sizes[i.id] || 0) : 0) }, 0)

  function human(bytes) {
    var units = ["B", "KB", "MB", "GB", "TB"], i = 0
    while (bytes >= 1024 && i < units.length - 1) { bytes /= 1024; i++ }
    return Commons.I18n.formatNumber(bytes, i > 1 ? 1 : 0) + " " + units[i]
  }

  function close() { open = false }
  function refresh() {
    scanner.running = true
    lister.running = true
  }
  onOpenChanged: if (open) { status = ""; refresh() }

  function readScan(out) {
    var s = {}
    out.trim().split("\n").forEach(function(line) {
      var f = line.split("|")
      if (f[0] === "ram") root.ram = [Number(f[1]), Number(f[2])]
      else if (f[0] === "disk") root.disk = [Number(f[1]), Number(f[2])]
      else if (f[0] === "profile") root.profile = f[1]
      else if (f[0] === "gaming") root.gaming = f[1] === "1"
      else {
        s[f[0]] = Number(f[1])
        if (f[0] === "orphans") root.orphanNames = f[2]
      }
    })
    root.sizes = s
  }

  function toggle(id) {
    var p = Object.assign({}, picked)
    p[id] = !p[id]
    picked = p
  }

  function cleanNow() {
    var ids = items.map(function(i) { return i.id }).filter(function(id) { return picked[id] && sizes[id] > 0 })
    if (busy) return
    if (!ids.length) { status = "Tidak ada yang perlu dibersihkan."; return }
    status = "Membersihkan…"
    cleaner.command = ["bash", script, "clean"].concat(ids)
    cleaner.running = true
  }

  Process {
    id: scanner
    command: ["bash", root.script, "scan"]
    stdout: StdioCollector { onStreamFinished: root.readScan(text) }
  }
  Process {
    id: lister
    command: ["bash", root.script, "apps"]
    stdout: StdioCollector {
      onStreamFinished: root.apps = text.trim().split("\n").filter(Boolean).map(function(line) {
        var f = line.split("|")
        return { name: f[0], size: Number(f[1]), source: f[2] }
      })
    }
  }
  Process {
    id: cleaner
    onExited: function(code) {
      root.status = code === 0 ? "Selesai, sudah bersih." : "Sebagian gagal atau dibatalkan."
      scanner.running = true
    }
  }
  Process {
    id: gamer
    onExited: scanner.running = true
  }

  // Dipakai entri di menu Omarchy
  ShellIpc {
    target: "rafael.cleanmyomarchy"
    function open(): void { root.open = true }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.gaming ? "󰊴" : "󰃢"
    tooltipText: root.gaming ? "Clean My Omarchy — mode gaming aktif" : "Clean My Omarchy"
    onPressed: root.open = !root.open
  }

  // Sekali saat dimuat, agar ikon bar tahu mode gaming masih aktif
  Component.onCompleted: scanner.running = true

  component Label: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: "Gabarito"
    font.weight: Font.Medium
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component Row2: Rectangle {
    default property alias content: inner.data
    width: parent ? parent.width : 0
    height: Style.space(48)
    radius: Style.cornerRadius
    color: Qt.alpha(root.fg, 0.05)
    Item {
      id: inner
      anchors.fill: parent
      anchors.leftMargin: Style.space(12)
      anchors.rightMargin: Style.space(12)
    }
  }

  component Meter: Column {
    property string title: ""
    property var pair: [0, 0]
    spacing: Style.space(4)
    Label { width: parent.width; text: title + "  " + root.human(pair[0] - pair[1]) + " / " + root.human(pair[0]); font.pixelSize: Style.font.bodySmall }
    Rectangle {
      width: parent.width
      height: Style.space(6)
      radius: height / 2
      color: Qt.alpha(root.fg, 0.12)
      Rectangle {
        width: pair[0] ? parent.width * (pair[0] - pair[1]) / pair[0] : 0
        height: parent.height
        radius: height / 2
        color: Commons.Color.accent
      }
    }
  }

  PanelWindow {
    id: modal
    visible: root.open
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "cleanmyomarchy"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.55)
      MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.min(Style.space(560), modal.width - Style.space(32))
      height: Math.min(Style.space(640), modal.height - Style.space(32))
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 0)
      focus: true
      Keys.onEscapePressed: root.close()
      // Klik di kartu tidak boleh menutup modal
      MouseArea { anchors.fill: parent; onClicked: card.forceActiveFocus() }

      Column {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: Style.space(20) }
        spacing: Style.space(14)

        Item {
          width: parent.width
          height: Style.space(44)
          Label {
            id: logo
            anchors.verticalCenter: parent.verticalCenter
            text: "󰃢"
            color: Commons.Color.accent
            font.pixelSize: Style.space(36)
          }
          Column {
            anchors { left: logo.right; leftMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            Label { text: "Clean My Omarchy"; font.pixelSize: Style.font.subtitle; font.bold: true }
            Label { text: "Bersihkan, rapikan, dan optimalkan"; color: root.dim; font.pixelSize: Style.font.bodySmall }
          }
          Button {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            iconText: "󰅖"
            tooltipText: "Tutup (Esc)"
            focusable: true
            foreground: root.fg
            fontFamily: "Gabarito"
            onClicked: root.close()
          }
        }

        Row {
          spacing: Style.space(6)
          Repeater {
            model: [["junk", "󰃢  Sampah"], ["apps", "󰀻  Aplikasi"], ["perf", "󰓅  Performa"]]
            Button {
              required property var modelData
              text: modelData[1]
              selected: root.tab === modelData[0]
              bordered: true
              focusable: true
              foreground: root.fg
              fontFamily: "Gabarito"
              onClicked: root.tab = modelData[0]
            }
          }
        }
      }

      Item {
        anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: Style.space(20) }

        // Sampah
        Item {
          anchors.fill: parent
          visible: root.tab === "junk"
          Flickable {
            anchors { top: parent.top; left: parent.left; right: parent.right; bottom: footer.top; bottomMargin: Style.space(10) }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: junkColumn.height
            Column {
              id: junkColumn
              width: parent.width
              spacing: Style.space(6)
              Repeater {
                model: root.items
                Row2 {
                  id: junkRow
                  required property var modelData
                  Label { id: glyph; anchors.verticalCenter: parent.verticalCenter; text: junkRow.modelData.icon; font.pixelSize: Style.font.icon }
                  Column {
                    anchors { left: glyph.right; leftMargin: Style.space(12); right: size.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                    Label { width: parent.width; text: junkRow.modelData.title }
                    Label { width: parent.width; text: junkRow.modelData.note; color: root.dim; font.pixelSize: Style.font.bodySmall }
                  }
                  Label { id: size; anchors { right: check.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter } text: root.sizes[junkRow.modelData.id] === undefined ? "…" : root.human(root.sizes[junkRow.modelData.id]) }
                  ToggleSwitch {
                    id: check
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    checked: !!root.picked[junkRow.modelData.id]
                    foreground: root.fg
                    onToggled: root.toggle(junkRow.modelData.id)
                  }
                }
              }
            }
          }
          Item {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: Style.space(40)
            Label { anchors { left: parent.left; right: cleanButton.left; verticalCenter: parent.verticalCenter } text: root.status || "Terpilih: " + root.human(root.total) }
            Button {
              id: cleanButton
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              iconText: "󰃢"
              text: cleaner.running ? "Membersihkan…" : "Bersihkan"
              bordered: true
              selected: true
              focusable: true
              foreground: root.fg
              fontFamily: "Gabarito"
              onClicked: root.cleanNow()
            }
          }
        }

        // Aplikasi
        Item {
          anchors.fill: parent
          visible: root.tab === "apps"
          TextField {
            id: search
            anchors { top: parent.top; left: parent.left; right: parent.right }
            placeholderText: "Cari aplikasi…"
            font.family: "Gabarito"
            onTextChanged: root.query = text.toLowerCase()
            Keys.onEscapePressed: root.close()
          }
          ListView {
            anchors { top: search.bottom; topMargin: Style.space(10); bottom: parent.bottom; left: parent.left; right: parent.right }
            clip: true
            spacing: Style.space(6)
            boundsBehavior: Flickable.StopAtBounds
            model: root.apps.filter(function(a) { return a.name.toLowerCase().indexOf(root.query) >= 0 })
            delegate: Row2 {
              id: appRow
              required property var modelData
              width: ListView.view.width
              Column {
                anchors { left: parent.left; right: remove.left; verticalCenter: parent.verticalCenter }
                Label { width: parent.width; text: appRow.modelData.name }
                Label { text: root.human(appRow.modelData.size) + " · " + appRow.modelData.source; color: root.dim; font.pixelSize: Style.font.bodySmall }
              }
              Button {
                id: remove
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                iconText: "󰩹"
                text: "Hapus"
                bordered: true
                focusable: true
                foreground: root.fg
                fontFamily: "Gabarito"
                onClicked: {
                  Quickshell.execDetached(["bash", root.script, "remove", appRow.modelData.source, appRow.modelData.name])
                  root.close()
                }
              }
            }
          }
        }

        // Performa
        Column {
          anchors.fill: parent
          visible: root.tab === "perf"
          spacing: Style.space(14)

          Meter { width: parent.width; title: "Memori"; pair: root.ram }
          Meter { width: parent.width; title: "Disk /"; pair: root.disk }

          Label { text: "Profil daya" }
          Row {
            spacing: Style.space(6)
            Repeater {
              model: [["power-saver", "󰌪  Hemat"], ["balanced", "󰗑  Seimbang"], ["performance", "󰓅  Performa"]]
              Button {
                required property var modelData
                text: modelData[1]
                selected: root.profile === modelData[0]
                bordered: true
                focusable: true
                foreground: root.fg
                fontFamily: "Gabarito"
                onClicked: {
                  root.profile = modelData[0]
                  root.bar.run("omarchy-powerprofiles-set autodetect " + modelData[0])
                }
              }
            }
          }

          Row2 {
            height: Style.space(64)
            Label { id: pad; anchors.verticalCenter: parent.verticalCenter; text: "󰊴"; color: Commons.Color.accent; font.pixelSize: Style.space(28) }
            Column {
              anchors { left: pad.right; leftMargin: Style.space(12); right: mode.left; verticalCenter: parent.verticalCenter }
              Label { width: parent.width; text: "Mode gaming"; font.bold: true }
              Label { width: parent.width; text: "Performa penuh, tanpa animasi, blur, notifikasi, dan idle"; color: root.dim; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; maximumLineCount: 2 }
            }
            ToggleSwitch {
              id: mode
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              checked: root.gaming
              busy: gamer.running
              foreground: root.fg
              onToggled: {
                gamer.command = ["bash", root.script, "gaming", root.gaming ? "off" : "on"]
                gamer.running = true
              }
            }
          }
        }
      }
    }
  }
}
