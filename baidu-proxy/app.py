"""Retired test proxy. Never return service credentials to browser clients."""

from flask import Flask, jsonify

app = Flask(__name__)


def retired():
    response = jsonify(error="Legacy voice proxy retired. Use the current website.")
    response.headers["Cache-Control"] = "no-store"
    return response, 410


@app.get("/")
def home():
    return retired()


@app.get("/baidu_token")
def legacy_access_token():
    return retired()


if __name__ == "__main__":
    app.run()
