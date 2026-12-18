import QtQuick
import qs.Commons
import ".."

Text {
    color: Tone.ink
    font.family: Tone.family
    font.pixelSize: Tone.body
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: Tone.finance ? Text.QtRendering : Text.NativeRendering
}
