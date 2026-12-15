
import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property color notchColor: "#000000"
    // Canto de luz (modo glass): lados, base y curvas; nunca el borde
    // superior, que va pegado al borde de la pantalla.
    property color rimColor: "transparent"

    property real notchWidth: 220
    property real notchHeight: 42
    property real cornerWing: 18
    property real topOffset: 0

    implicitWidth: notchWidth
    implicitHeight: notchHeight

    // Cuerpo principal.
    Rectangle {
        x: root.cornerWing
        y: root.topOffset

        width: root.notchWidth - root.cornerWing * 2
        height: root.notchHeight - root.topOffset

        color: root.notchColor

        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: 21
        bottomRightRadius: 21
    }

    // Unión curva izquierda con el borde superior.
    Shape {
        x: 0
        y: root.topOffset

        width: root.cornerWing
        height: root.cornerWing

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.notchColor
            strokeWidth: 0

            startX: 0
            startY: 0

            PathLine {
                x: root.cornerWing
                y: 0
            }

            PathLine {
                x: root.cornerWing
                y: root.cornerWing
            }

            PathCubic {
                control1X: root.cornerWing
                control1Y: root.cornerWing * 0.25
                control2X: root.cornerWing * 0.35
                control2Y: 0
                x: 0
                y: 0
            }
        }
    }

    // Unión curva derecha con el borde superior.
    Shape {
        x: root.notchWidth - root.cornerWing
        y: root.topOffset

        width: root.cornerWing
        height: root.cornerWing

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.notchColor
            strokeWidth: 0

            startX: root.cornerWing
            startY: 0

            PathLine {
                x: 0
                y: 0
            }

            PathLine {
                x: 0
                y: root.cornerWing
            }

            PathCubic {
                control1X: 0
                control1Y: root.cornerWing * 0.25
                control2X: root.cornerWing * 0.65
                control2Y: 0
                x: root.cornerWing
                y: 0
            }
        }
    }

    // Canto del cuerpo: se recorta desde la altura de las alas para
    // que empalme con el trazo de las curvas sin duplicar la línea.
    Item {
        x: root.cornerWing
        y: root.topOffset + root.cornerWing
        width: root.notchWidth - root.cornerWing * 2
        height: Math.max(0, root.notchHeight - root.topOffset - root.cornerWing)
        clip: true
        visible: root.rimColor.a > 0

        Rectangle {
            y: -root.cornerWing
            width: parent.width
            height: root.notchHeight - root.topOffset
            color: "transparent"
            border.width: 1
            border.color: root.rimColor
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: 21
            bottomRightRadius: 21
        }
    }

    // Trazo de las curvas de las alas.
    Shape {
        x: 0
        y: root.topOffset
        width: root.notchWidth
        height: root.cornerWing
        visible: root.rimColor.a > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.rimColor
            strokeWidth: 1
            startX: root.cornerWing + 0.5
            startY: root.cornerWing
            PathCubic {
                control1X: root.cornerWing + 0.5
                control1Y: root.cornerWing * 0.25
                control2X: root.cornerWing * 0.35
                control2Y: 0.5
                x: 0
                y: 0.5
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.rimColor
            strokeWidth: 1
            startX: root.notchWidth - root.cornerWing - 0.5
            startY: root.cornerWing
            PathCubic {
                control1X: root.notchWidth - root.cornerWing - 0.5
                control1Y: root.cornerWing * 0.25
                control2X: root.notchWidth - root.cornerWing * 0.35
                control2Y: 0.5
                x: root.notchWidth
                y: 0.5
            }
        }
    }
}
