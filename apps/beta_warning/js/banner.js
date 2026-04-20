/*!
 * SPDX-FileCopyrightText: 2026 Nextcloud contributors
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
(function () {
	'use strict'

	var APP_ID = 'beta_warning'
	var BANNER_ID = 'beta-warning-banner'
	var DISMISS_KEY = 'beta_warning_dismissed_v1'

	var MESSAGE_KEY = 'Beta — data may be wiped without notice.'
	var DISMISS_KEY_LABEL = 'Dismiss'

	function translate(key) {
		if (typeof window.t === 'function') {
			try { return window.t(APP_ID, key) } catch (e) {}
		}
		return key
	}

	function warningIconSVG() {
		var ns = 'http://www.w3.org/2000/svg'
		var svg = document.createElementNS(ns, 'svg')
		svg.setAttribute('viewBox', '0 0 24 24')
		svg.setAttribute('width', '16')
		svg.setAttribute('height', '16')
		svg.setAttribute('aria-hidden', 'true')
		svg.setAttribute('focusable', 'false')
		var path = document.createElementNS(ns, 'path')
		path.setAttribute('d', 'M12 2 1 21h22L12 2Zm0 5 8.5 14h-17L12 7Zm-1 5v5h2v-5h-2Zm0 6v2h2v-2h-2Z')
		path.setAttribute('fill', 'currentColor')
		svg.appendChild(path)
		return svg
	}

	function buildBanner() {
		var banner = document.createElement('div')
		banner.id = BANNER_ID
		banner.setAttribute('role', 'status')
		banner.className = 'beta-warning'

		var icon = warningIconSVG()
		icon.classList.add('beta-warning__icon')

		var text = document.createElement('span')
		text.className = 'beta-warning__text'
		text.textContent = translate(MESSAGE_KEY)

		var close = document.createElement('button')
		close.type = 'button'
		close.className = 'beta-warning__close'
		close.setAttribute('aria-label', translate(DISMISS_KEY_LABEL))
		close.title = translate(DISMISS_KEY_LABEL)
		close.innerHTML = '&times;'
		close.addEventListener('click', function () {
			try { sessionStorage.setItem(DISMISS_KEY, '1') } catch (e) {}
			banner.remove()
		})

		banner.appendChild(icon)
		banner.appendChild(text)
		banner.appendChild(close)
		return banner
	}

	function tryInject() {
		try {
			if (sessionStorage.getItem(DISMISS_KEY) === '1') return
		} catch (e) {}

		if (document.getElementById(BANNER_ID)) return

		var header = document.querySelector('.files-list__header')
		if (!header || !header.parentNode) return

		header.parentNode.insertBefore(buildBanner(), header)
	}

	function start() {
		tryInject()
		var observer = new MutationObserver(function () { tryInject() })
		observer.observe(document.body, { childList: true, subtree: true })
	}

	if (document.readyState === 'loading') {
		document.addEventListener('DOMContentLoaded', start)
	} else {
		start()
	}
})()
