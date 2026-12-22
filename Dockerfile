##################################################################
#                            Build Stage                         #
##################################################################

FROM ruby:3.3.4-bookworm AS build

# Set build shell
SHELL ["/bin/bash", "-c"]

# Use root user
USER root

ARG BUILD_PACKAGES="git libicu-dev libpq-dev ca-certificates curl gnupg"
ARG BUILD_SCRIPT=" \
    set -uex \
 && mkdir -p /etc/apt/keyrings \
 && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
  | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
 && echo \"deb [signed-by=/etc/apt/keyrings/nodesource.gpg] \
    https://deb.nodesource.com/node_22.x nodistro main\" \
  > /etc/apt/sources.list.d/nodesource.list \
 && apt-get update \
 && apt-get install nodejs -y \
 && npm install -g yarn \
 && yarn set version 1.22.21 \
"
ARG BUNDLE_WITHOUT="development:metrics:test"
ARG BUNDLER_VERSION="2.5.23"
ARG POST_BUILD_SCRIPT=" \
    DEFACE_ENABLED=1 bundle exec rails deface:precompile \
 && bundle exec rails assets:precompile \
"
ARG RAILS_DB_ADAPTER="nulldb"
ARG SKIP_MEMCACHE_CHECK="true"
ARG RAILS_ENV="production"
ARG SECRET_KEY_BASE="thisneedstobeset"
ARG CUSTOMIZATION_OUTPUT="false"
ARG DEFACE_ENABLED="0"

# Install packages needed at buildtime
RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y ${BUILD_PACKAGES}

RUN [[ ${BUILD_SCRIPT} ]] && bash -c "${BUILD_SCRIPT}"

# Install specific versions of dependencies
RUN gem install bundler:${BUNDLER_VERSION} --no-document

# TODO: Load artifacts

# set up app-src directory
COPY ./Gemfile ./Gemfile.lock /app-src/
WORKDIR /app-src

# Run deployment
RUN gem update --system \
 && bundle config set --local deployment 'true' \
 && bundle config set --local without ${BUNDLE_WITHOUT} \
 && bundle package \
 && bundle install \
 && bundle clean

COPY ./package.json ./yarn.lock /app-src/
COPY ./packages /app-src/packages
RUN yarn install --frozen-lockfile --ignore-engines

# set up app-src directory
COPY . /app-src

RUN [[ ${POST_BUILD_SCRIPT} ]] && bash -c "${POST_BUILD_SCRIPT}"

# TODO: Save artifacts

RUN rm -rf vendor/cache/ .git


##################################################################
#                            Run Stage                           #
##################################################################

# This image will be replaced by Openshift
FROM ruby:3.3.4-slim-bookworm AS app

# Set runtime shell
SHELL ["/bin/bash", "-c"]

ARG BUNDLE_WITHOUT="development:metrics:test"
ARG BUNDLER_VERSION="2.5.6"
ARG RUN_PACKAGES="git imagemagick libicu-dev libpq5 poppler-utils p7zip-full wkhtmltopdf libgeos-dev libgeos++-dev"
ARG CUSTOMIZATION_OUTPUT="false"
ENV TZ="Europe/Zurich"

# Prepare apt-get
RUN export DEBIAN_FRONTEND=noninteractive \
 && apt-get update \
 && apt-get upgrade -y \
 # Install libpaper1 seperately, because statx is broken on APPUiO build
 && apt-get install -y ucf \
 && apt-get download libpaper1 \
 && dpkg --unpack libpaper1*.deb \
 && rm /var/lib/dpkg/info/libpaper1\:amd64.postinst \
 && dpkg --configure libpaper1 \
 && apt-get install -yf \
 && rm libpaper1*.deb \
 # Install the Packages we need at runtime
 && apt-get -y install ${RUN_PACKAGES} \
            adduser neovim curl \
 # Clean up after ourselves
 && unset DEBIAN_FRONTEND

# Add user
RUN adduser --disabled-password --uid 1001 --gid 0 --gecos "" --shell /bin/bash app

# Copy deployment ready source code from build
COPY --from=build /app-src /app-src
COPY docker/ /
WORKDIR /app-src

RUN chgrp -R 0 /app-src \
 && chmod -R u+w,g=u /app-src

ENV HOME=/app-src

# Install specific versions of dependencies
RUN gem install bundler:${BUNDLER_VERSION} --no-document

# Use cached gems

RUN gem update --system \
 && bundle config set --local deployment 'true' \
 && bundle config set --local without ${BUNDLE_WITHOUT} \
 && bundle

# Build metadata from the pipeline (BUILD_COMMIT is the Sentry release). Last, as it
# changes with every commit and would invalidate the cache of every layer after it.
ARG GITHUB_SHA
ARG GITHUB_REPOSITORY
ARG GITHUB_REPOSITORY_URL
ARG GITHUB_REF_NAME
ENV BUILD_COMMIT="${GITHUB_SHA}" \
    BUILD_REPO="${GITHUB_REPOSITORY}" \
    BUILD_REPO_URL="${GITHUB_REPOSITORY_URL}" \
    BUILD_REF="${GITHUB_REF_NAME}"

USER 1001

CMD ["bundle", "exec", "puma", "-t", "8"]
