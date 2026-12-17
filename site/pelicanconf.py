# Pelican settings for the Common Evals results site. Build from site/:
#   pipenv run pelican content           # local build into output/
#   pipenv run pelican --listen -r       # serve on localhost:8000 and rebuild
# publishconf.py extends this for GitHub Pages.

AUTHOR = "One Project"
SITENAME = "Common Evals"
SITEURL = ""
TIMEZONE = "UTC"
DEFAULT_LANG = "en"

PATH = "content"
THEME = "theme"
RELATIVE_URLS = True

# The eval_runs plugin renders every runs/<id>/run.json in the repository.
PLUGIN_PATHS = ["plugins"]
PLUGINS = ["eval_runs"]
EVAL_RUNS_PATH = "../runs"

# The site has pages and runs only: no blog articles, feeds, or taxonomies.
DIRECT_TEMPLATES = ["index"]
ARTICLE_PATHS = []
PAGE_PATHS = ["pages"]
DISPLAY_PAGES_ON_MENU = True
FEED_ALL_ATOM = None
CATEGORY_FEED_ATOM = None
TRANSLATION_FEED_ATOM = None
AUTHOR_FEED_ATOM = None
AUTHOR_FEED_RSS = None
TAG_SAVE_AS = ""
TAGS_SAVE_AS = ""
CATEGORY_SAVE_AS = ""
CATEGORIES_SAVE_AS = ""
AUTHOR_SAVE_AS = ""
AUTHORS_SAVE_AS = ""
ARCHIVES_SAVE_AS = ""
