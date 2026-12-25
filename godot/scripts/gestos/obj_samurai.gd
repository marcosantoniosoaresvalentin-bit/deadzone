extends RefCounted
## Objeto do gesto "Samurai" (a animação está em scripts/gestos/samurai.gd). Fica separado porque o arquivo do gesto
## puxa scripts/poses.gd inteiro, que só serve para montar o clipe no bake: a partida e o saguão leem só isto
## (scripts/emotes.gd LIST["samurai"]["obj"] -> scripts/gesto_obj.gd criar). Formato do OBJ: ver scripts/gesto_obj.gd.
const CLIP := "Emote_Samurai"
## pegada de espada: o cabo cruza a palma na diagonal (gira ALFA graus em X na mão) e a guarda fica perto do punho
const ALFA := 35.0
const KY := -0.06
const OBJ := {"tipo": "katana", "mostra": [0.5, 3.9], "entra": 0.38, "sai": 0.75,
	"chaves": [[0.0, "rh", Vector3(0.0, KY * 0.819152, KY * 0.573576), Vector3(ALFA, 0.0, 0.0)]]}
