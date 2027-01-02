import { useEffect } from 'react'
import type { RefObject } from 'react'

// oxlint-disable-next-line import/no-named-as-default -- hls.js exports the documented default Hls class under the same name.
import Hls from 'hls.js'

export const useHls = (
  videoRef: RefObject<HTMLVideoElement | null>,
  src: string,
) => {
  useEffect(() => {
    const video = videoRef.current
    if (!video) {
      return
    }

    let hls: Hls | null = null

    if (
      // oxlint-disable-next-line import/no-named-as-default-member -- hls.js documents this typed static API.
      Hls.isSupported() &&
      (src.endsWith('.m3u8') || src.includes('/stream'))
    ) {
      hls = new Hls({
        enableWorker: true,
        lowLatencyMode: true,
      })
      hls.loadSource(src)
      hls.attachMedia(video)
    } else {
      video.setAttribute('src', src)
    }

    return () => {
      if (hls) {
        hls.destroy()
      }
    }
  }, [src, videoRef])
}
