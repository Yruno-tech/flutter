import requests
from flask_cors import CORS
from flask import Flask, request, jsonify
from PIL import Image
from transformers import AutoImageProcessor, AutoModelForImageClassification
import random

app = Flask(__name__)
CORS(app, resources={r"/*": {"origins": "*"}})

model_name = "skshmjn/Pokemon-classifier-gen9-1025"

processor = AutoImageProcessor.from_pretrained(model_name)
model = AutoModelForImageClassification.from_pretrained(model_name)

efectividades = {
    "fire": {"grass": 2, "water": 0.5, "fire": 0.5},
    "water": {"fire": 2, "grass": 0.5, "water": 0.5},
    "grass": {"water": 2, "fire": 0.5, "grass": 0.5},
    "electric": {"water": 2, "grass": 0.5, "electric": 0.5},
    "normal": {}
}

cache_tipos = {}
cache_rareza = {}

# ------------------ PREDICT ------------------
@app.route('/predict', methods=['POST'])
def predict():
    if 'image' not in request.files:
        return jsonify({"error": "No se envió imagen"}), 400

    file = request.files['image']

    try:
        image = Image.open(file).convert("RGB")
    except:
        return jsonify({"error": "Imagen inválida"}), 400

    inputs = processor(images=image, return_tensors="pt")
    outputs = model(**inputs)

    logits = outputs.logits
    predicted_class_idx = logits.argmax(-1).item()
    label = model.config.id2label[predicted_class_idx]

    nombre_limpio = limpiar_nombre(label)
    tipos = obtener_tipos(nombre_limpio)
    rareza = obtener_rareza(nombre_limpio)

    if rareza == "legendario":
        vida_min, vida_max = 90, 120
        ataque_min, ataque_max = 80, 115
    elif rareza == "pseudo-legendario":
        vida_min, vida_max = 80, 110
        ataque_min, ataque_max = 70, 105
    elif rareza == "singular":
        vida_min, vida_max = 70, 100
        ataque_min, ataque_max = 60, 95
    else:
        vida_min, vida_max = 60, 90
        ataque_min, ataque_max = 50, 85

    pokemon = {
        "id": predicted_class_idx + 1,  # ✅ ID del 1 al 1025
        "pokemon": label,
        "numero": predicted_class_idx + 1,
        "tipos": tipos,
        "vida": random.randint(vida_min, vida_max),
        "ataque": random.randint(ataque_min, ataque_max),
        "velocidad": random.randint(50, 100),
        "rareza": rareza
    }

    return jsonify(pokemon)

# ------------------ TIPOS ------------------
def limpiar_nombre(nombre):
    return nombre.lower().replace(" ", "-")

def obtener_tipos(pokemon):
    if pokemon in cache_tipos:
        return cache_tipos[pokemon]

    url = f"https://pokeapi.co/api/v2/pokemon/{pokemon}"
    response = requests.get(url)

    if response.status_code != 200:
        return ["normal"]

    data = response.json()
    tipos = [t["type"]["name"] for t in data["types"]]

    cache_tipos[pokemon] = tipos
    return tipos


def obtener_rareza(pokemon):
    if pokemon in cache_rareza:
        return cache_rareza[pokemon]

    url = f"https://pokeapi.co/api/v2/pokemon-species/{pokemon}"
    response = requests.get(url)

    if response.status_code != 200:
        return "desconocida"

    data = response.json()
    capture_rate = data.get("capture_rate", 0)

    if capture_rate <= 3:
        rareza = "legendario"
    elif capture_rate <= 45:
        rareza = "pseudo-legendario"
    elif capture_rate <= 150:
        rareza = "singular"
    else:
        rareza = "común"

    cache_rareza[pokemon] = rareza
    return rareza

# ------------------ DAÑO ------------------
def calcular_multiplicador(tipos_atacante, tipos_defensor):
    mult = 1.0
    for ta in tipos_atacante:
        for td in tipos_defensor:
            mult *= efectividades.get(ta, {}).get(td, 1)
    return mult

def calcular_daño(atacante, defensor):
    mult = calcular_multiplicador(atacante["tipos"], defensor["tipos"])
    daño = int(atacante["ataque"] * mult)
    return daño, mult

# ------------------ BATALLA ------------------
def batalla(e1, e2):
    i, j = 0, 0
    log = []

    while i < len(e1) and j < len(e2):
        p1 = e1[i]
        p2 = e2[j]

        velocidad1 = p1.get('velocidad', 0)
        velocidad2 = p2.get('velocidad', 0)

        log.append(
            f"{p1['pokemon']} ({velocidad1}) vs {p2['pokemon']} ({velocidad2})"
        )

        while p1["vida"] > 0 and p2["vida"] > 0:
            if velocidad1 >= velocidad2:
                atacante, defensor = p1, p2
            else:
                atacante, defensor = p2, p1

            daño, mult = calcular_daño(atacante, defensor)
            defensor["vida"] -= daño
            log.append(
                f"{atacante['pokemon']} → {daño} daño a {defensor['pokemon']} ({mult}x)"
            )

            if defensor["vida"] <= 0:
                log.append(f"{defensor['pokemon']} derrotado")
                if defensor is p1:
                    i += 1
                else:
                    j += 1
                break

            # Contrataque del segundo
            daño, mult = calcular_daño(defensor, atacante)
            atacante["vida"] -= daño
            log.append(
                f"{defensor['pokemon']} → {daño} daño a {atacante['pokemon']} ({mult}x)"
            )

            if atacante["vida"] <= 0:
                log.append(f"{atacante['pokemon']} derrotado")
                if atacante is p1:
                    i += 1
                else:
                    j += 1
                break

    ganador = "jugador" if i < len(e1) else "ia"
    return ganador, log

# ------------------ IA ------------------
@app.route('/equipo_ia')
def equipo_ia():
    nombres = list(cache_tipos.keys()) or ["pikachu", "charmander", "squirtle"]

    equipo = []
    for _ in range(3):
        nombre = random.choice(nombres)
        equipo.append({
            "pokemon": nombre,
            "numero": None,
            "tipos": obtener_tipos(nombre),
            "vida": random.randint(60, 100),
            "ataque": random.randint(50, 100),
            "rareza": obtener_rareza(nombre)
        })

    return jsonify(equipo)

# ------------------ ENDPOINT BATALLA ------------------
@app.route('/battle', methods=['POST'])
def battle():
    data = request.json

    ganador, log = batalla(data["equipo1"], data["equipo2"])

    return jsonify({
        "ganador": ganador,
        "log": log
    })

# ------------------
if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)