const ACTION = "recording_studio_identity_visit"

function streamActions() {
  if (typeof window === "undefined" || !window.Turbo) return null
  return window.Turbo.StreamActions || null
}

function registerIdentityVisit() {
  const actions = streamActions()
  if (!actions || actions[ACTION]) return

  actions[ACTION] = function () {
    const url = this.getAttribute("url")
    if (url) window.Turbo.visit(url)
  }
}

registerIdentityVisit()
if (typeof document !== "undefined") {
  document.addEventListener("turbo:load", registerIdentityVisit)
}

export { registerIdentityVisit }
