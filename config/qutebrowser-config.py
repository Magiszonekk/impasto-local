# Zarządzane przez impasto-local (apply.sh kopiuje do ~/.config/qutebrowser/config.py)
config.load_autoconfig()

# Blokowanie: listy hostów + filtry URL (python-adblock, silnik Brave)
c.content.blocking.enabled = True
c.content.blocking.method = "both"
c.content.blocking.adblock.lists = [
    # listy domyślne w Brave
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/filters.txt",
    "https://easylist.to/easylist/easyprivacy.txt",
    "https://raw.githubusercontent.com/brave/adblock-lists/master/brave-lists/brave-firstparty.txt",
    "https://secure.fanboy.co.nz/fanboy-cookiemonster_ubo.txt",
    "https://secure.fanboy.co.nz/fanboy-mobile-notifications.txt",
    # dodatkowe z uBlocka
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/badware.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/privacy.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/unbreak.txt",
    # polska lista
    "https://raw.githubusercontent.com/MajkiIT/polish-ads-filter/master/polish-adblock-filters/adblock.txt",
]
