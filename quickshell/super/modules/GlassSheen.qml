import QtQuick

// Capa superior del material glass: canto de luz de 1px y un brillo
// suave arriba que se desvanece. Va como primer hijo de la superficie
// (queda sobre el relleno y debajo del contenido) y toma su radio.
Rectangle {
    id: sheen

    property var theme

    anchors.fill: parent
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    visible: !!theme && theme.glassEnabled

    color: "transparent"
    border.width: 1
    border.color: theme ? theme.glassRim : "transparent"

    gradient: Gradient {
        GradientStop { position: 0.0; color: sheen.theme ? sheen.theme.glassSheen : "transparent" }
        GradientStop { position: 0.5; color: "transparent" }
    }
}
