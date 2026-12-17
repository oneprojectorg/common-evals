# Settings for the GitHub Pages build. The Pages workflow passes SITEURL from
# actions/configure-pages, so a custom domain needs no change here.
import os
import sys

sys.path.append(os.curdir)
from pelicanconf import *  # noqa: E402,F403

SITEURL = os.environ.get("SITEURL", "https://oneprojectorg.github.io/common-evals")
RELATIVE_URLS = False
DELETE_OUTPUT_DIRECTORY = True
