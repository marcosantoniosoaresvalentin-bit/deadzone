extends RefCounted
## Objeto do gesto "Campeão" (a animação está em scripts/gestos/campeao.gd). Fica separado porque o arquivo do gesto
## puxa scripts/poses.gd inteiro, que só serve para montar o clipe no bake: a partida e o saguão leem só isto
## (scripts/emotes.gd LIST["campeao"]["obj"] -> scripts/gesto_obj.gd criar). Formato do OBJ: ver scripts/gesto_obj.gd.
const CLIP := "Emote_Campeao"
## objeto (scripts/gesto_obj.gd): "maos" nas alças (inclina para a frente ao mostrar), "lh" enquanto a direita
## troca para a haste, "rh" segurando pela haste
const OBJ := {"tipo": "trofeu", "mostra": [0.5, 4.1], "entra": 0.4, "sai": 0.28, "chaves": [
	[0.0, "maos", Vector3(0, -0.012, 0), Vector3.ZERO],
	[2.62, "maos", Vector3(0, -0.012, 0), Vector3.ZERO],
	[2.92, "maos", Vector3(0, -0.0118, -0.0021), Vector3(10, 0, 0)],
	[3.12, "maos", Vector3(0, -0.0118, -0.0021), Vector3(10, 0, 0)],
	[3.3, "maos", Vector3(0, -0.012, 0), Vector3.ZERO],
	[3.36, "lh", Vector3(-0.1344, -0.012, 0.0489), Vector3(0, 20, 0)],
	[3.5, "lh", Vector3(-0.1344, -0.012, 0.0489), Vector3(0, 20, 0)],
	[3.55, "rh", Vector3(0, 0.15, 0), Vector3(0, -30, 0)]]}
