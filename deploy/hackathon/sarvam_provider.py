"""Server-only bounded Sarvam speech calls; no audio is persisted."""

import base64
import io
import wave

import httpx

LANGUAGES = {"en-IN", "hi-IN", "kn-IN"}


def validate_wav(audio):
    if not audio or len(audio) > 850_000:
        raise ValueError("Audio must be a WAV recording of at most 25 seconds")
    try:
        with wave.open(io.BytesIO(audio), "rb") as stream:
            frames = stream.getnframes()
            if (stream.getnchannels() != 1 or stream.getsampwidth() != 2 or
                stream.getframerate() != 16000 or not 0 < frames <= 400000 or
                len(stream.readframes(frames)) != frames * 2):
                raise ValueError("Unsupported audio")
    except (wave.Error, EOFError):
        raise ValueError("Invalid WAV") from None


class SarvamProvider:
    def __init__(self, key, speaker, transport=None):
        self.key, self.speaker, self.transport = key, speaker, transport

    async def _post(self, path, **kwargs):
        async with httpx.AsyncClient(timeout=30, transport=self.transport,
                                     follow_redirects=False) as client:
            async with client.stream("POST", "https://api.sarvam.ai/" + path,
                headers={"api-subscription-key": self.key}, **kwargs) as response:
                response.raise_for_status()
                data = bytearray()
                async for chunk in response.aiter_bytes():
                    data.extend(chunk)
                    if len(data) > 8_000_000:
                        raise ValueError("Speech response too large")
        import json
        return json.loads(data)

    async def transcribe(self, audio, language):
        validate_wav(audio)
        if language not in LANGUAGES:
            raise ValueError("Unsupported language")
        result = await self._post("speech-to-text",
            files={"file": ("recording.wav", audio, "audio/wav")},
            data={"model": "saaras:v4", "mode": "transcribe", "language_code": language})
        text = result.get("transcript")
        if not isinstance(text, str) or not 0 < len(text.strip()) <= 2000:
            raise ValueError("No usable transcript")
        return {"transcript": text, "language_code": result.get("language_code")}

    async def speak(self, text, language):
        if language not in LANGUAGES or not 0 < len(text) <= 2500:
            raise ValueError("Unsupported speech request")
        result = await self._post("text-to-speech", json={
            "text": text, "language_code": language, "model": "bulbul:v4-flash",
            "speaker": self.speaker})
        audios = result.get("audios")
        if not isinstance(audios, list) or not 0 < len(audios) <= 5:
            raise ValueError("Invalid speech response")
        for audio in audios:
            decoded = base64.b64decode(audio, validate=True)
            with wave.open(io.BytesIO(decoded), "rb") as stream:
                if stream.getnframes() / stream.getframerate() > 180:
                    raise ValueError("Speech response too long")
        return audios
