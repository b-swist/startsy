export function set_timeout(delay, callback) {
  window.setTimeout(callback, delay);
}

export function redirect(url) {
  window.location.assign(url);
}
