# Monochrome toolbars. FreeCAD's icons are full-color SVGs with no monochrome
# set and no stylesheet hook to tint them, so every toolbar gets a Qt graphics
# effect that renders it in grayscale: icons, checked states, the workbench
# selector. Menus, the tree and the 3D view are left alone (an effect on a
# parent of the OpenGL view would break it).
#
# Off switch, in the Python console or Tools > Edit parameters:
#   App.ParamGet("User parameter:BaseApp/Preferences/Mod/Black").SetBool("MonochromeToolbars", False)
#
# FreeCAD exec()s this file inside a function, so names defined here are not
# visible from nested functions as globals: everything lives in one function
# that imports what it needs.


def _black_monochrome_toolbars():
	import FreeCAD
	import FreeCADGui
	from PySide import QtCore, QtGui, QtWidgets

	params = FreeCAD.ParamGet("User parameter:BaseApp/Preferences/Mod/Black")
	if not params.GetBool("MonochromeToolbars", True):
		return
	window = FreeCADGui.getMainWindow()
	if window is None:
		return

	def apply():
		for bar in window.findChildren(QtWidgets.QToolBar):
			if bar.graphicsEffect() is None:
				effect = QtWidgets.QGraphicsColorizeEffect(bar)
				# Colorize is "grayscale, then screen with the color": black
				# leaves plain grayscale.
				effect.setColor(QtGui.QColor(0, 0, 0))
				bar.setGraphicsEffect(effect)

	# Toolbars come and go with workbenches and edit modes and there is no
	# signal for "a toolbar was created"; a slow poll costs nothing.
	timer = QtCore.QTimer(window)
	timer.setObjectName("BlackMonochromeToolbars")
	timer.setInterval(1500)
	timer.timeout.connect(apply)
	timer.start()
	QtCore.QTimer.singleShot(0, apply)


_black_monochrome_toolbars()
