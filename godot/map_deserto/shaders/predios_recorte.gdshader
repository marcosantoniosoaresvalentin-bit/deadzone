// Grades e telas dos prédios: recorte pela transparência da textura, dos dois lados.
shader_type spatial;
render_mode cull_disabled;
#define RECORTE
#include "res://map_deserto/shaders/predios.gdshaderinc"
