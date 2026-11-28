import asyncio
import shutil


class FfmpegUnavailable(RuntimeError):
    pass


class FfmpegService:
    def __init__(self, executable: str, chunk_seconds: int):
        self.executable, self.chunk_bytes = executable, 16000 * 2 * chunk_seconds

    @property
    def available(self) -> bool:
        return shutil.which(self.executable) is not None

    async def chunks(self, stream_url: str):
        if not self.available:
            raise FfmpegUnavailable(self.executable)
        process = await asyncio.create_subprocess_exec(
            self.executable,
            "-hide_banner",
            "-loglevel",
            "warning",
            "-nostdin",
            "-rw_timeout",
            "15000000",
            "-i",
            stream_url,
            "-vn",
            "-ac",
            "1",
            "-ar",
            "16000",
            "-f",
            "s16le",
            "pipe:1",
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
        )
        try:
            while process.returncode is None:
                data = await process.stdout.readexactly(self.chunk_bytes)
                yield data
        except asyncio.IncompleteReadError as exc:
            if exc.partial:
                yield exc.partial
        finally:
            if process.returncode is None:
                process.terminate()
            await process.wait()
