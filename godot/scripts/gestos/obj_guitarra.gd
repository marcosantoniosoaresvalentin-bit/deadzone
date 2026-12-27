extends RefCounted
## Objeto do gesto "Solo de Guitarra" (a animação está em scripts/gestos/guitarra.gd). Fica separado porque o arquivo do gesto
## puxa scripts/poses.gd inteiro, que só serve para montar o clipe no bake: a partida e o saguão leem só isto
## (scripts/emotes.gd LIST["guitarra"]["obj"] -> scripts/gesto_obj.gd criar). Formato do OBJ: ver scripts/gesto_obj.gd.
const CLIP := "Emote_Guitarra"
## objeto (scripts/gesto_obj.gd): guitarra presa no peito (corpo na frente do quadril direito, braço para a esquerda)
## "f": na personagem a guitarra gira 3° no próprio braço e afasta 4 mm (o topo do corpo encostava na blusa dela)
const OBJ := {"tipo": "guitarra", "mostra": [0.4, 5.2], "entra": 0.3, "sai": 0.34, "f": [Vector3(0, 0, 0.004), Vector3(3, 0, 0)], "chaves": [
	[0.0, "peito", Vector3(-0.085, -0.27, 0.225), Vector3(-16, -16, 32)],
	[0.62, "peito", Vector3(-0.085, -0.27, 0.225), Vector3(-16, -16, 32)],
	[0.82, "peito", Vector3(-0.085, -0.27, 0.24), Vector3(-20, -16, 30)],
	[1.1, "peito", Vector3(-0.085, -0.27, 0.225), Vector3(-16, -16, 32)],
	[2.7, "peito", Vector3(-0.085, -0.27, 0.225), Vector3(-16, -16, 32)],
	[3.05, "peito", Vector3(-0.07, -0.27, 0.235), Vector3(-10, -12, 50)],
	[3.2, "peito", Vector3(-0.07, -0.27, 0.235), Vector3(-10, -12, 54)],
	[3.45, "peito", Vector3(-0.07, -0.27, 0.235), Vector3(-10, -12, 48)],
	[3.7, "peito", Vector3(-0.07, -0.27, 0.235), Vector3(-10, -12, 54)],
	[3.95, "peito", Vector3(-0.07, -0.27, 0.235), Vector3(-10, -12, 50)],
	[4.3, "peito", Vector3(-0.085, -0.27, 0.225), Vector3(-16, -16, 32)],
	[4.6, "peito", Vector3(-0.085, -0.27, 0.248), Vector3(-19, -16, 33)],
	[4.74, "peito", Vector3(-0.085, -0.272, 0.265), Vector3(-22, -16, 28)],
	[4.88, "peito", Vector3(-0.085, -0.27, 0.25), Vector3(-18, -15, 34)],
	[5.05, "peito", Vector3(-0.08, -0.27, 0.23), Vector3(-12, -14, 40)],
	[6.0, "peito", Vector3(-0.08, -0.27, 0.23), Vector3(-12, -14, 40)]]}
