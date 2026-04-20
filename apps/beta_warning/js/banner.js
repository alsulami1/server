/*!
 * SPDX-FileCopyrightText: 2026 Nextcloud contributors
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
(function() {
	'use strict'

	var BANNER_ID = 'beta-warning-banner'
	var DISMISS_KEY = 'beta_warning_dismissed_v1'

	function renderBanner() {
		if (document.getElementById(BANNER_ID)) {
			return
		}
		if (window.sessionStorage && sessionStorage.getItem(DISMISS_KEY) === '1') {
			return
		}

		var host = document.querySelector('#app-content')
			|| document.querySelector('main#content')
			|| document.body
		if (!host) {
			return
		}

		var banner = document.createElement('div')
		banner.id = BANNER_ID
		banner.setAttribute('role', 'alert')

		var text = document.createElement('span')
		text.className = 'beta-warning-banner__text'
		text.textContent = 'Beta release: this instance is not production-ready. '
			+ 'Your data may be wiped at any time without notice — please do not rely on it for important files.'

		var close = document.createElement('button')
		close.type = 'button'
		close.className = 'beta-warning-banner__close'
		close.setAttribute('aria-label', 'Dismiss beta warning')
		close.textContent = '\u00d7'
		close.addEventListener('click', function() {
			if (window.sessionStorage) {
				sessionStorage.setItem(DISMISS_KEY, '1')
			}
			banner.remove()
		})

		banner.appendChild(text)
		banner.appendChild(close)
		host.insertBefore(banner, host.firstChild)
	}

	if (document.readyState === 'loading') {
		document.addEventListener('DOMContentLoaded', renderBanner)
	} else {
		renderBanner()
	}

	window.addEventListener('hashchange', renderBanner)
})()
