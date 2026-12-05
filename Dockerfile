FROM ghcr.io/astral-sh/uv:0.13.10 AS uv

# A base ocfweb Dockerfile containing the code and dependencies.
# This doesn't run the website or the background worker; see Dockerfile.* for those.
FROM theocf/debian:bookworm AS base

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        locales \
        nginx \
        redis-tools \
        runit \
        yui-compressor \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN install -d --owner=nobody /opt/ocfweb /etc/ocfweb

ENV UV_PYTHON_INSTALL_DIR=/opt/python \
    UV_PYTHON_PREFERENCE=only-managed \
    UV_PROJECT_ENVIRONMENT=/opt/ocfweb/venv \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy

WORKDIR /opt/ocfweb

COPY pyproject.toml uv.lock .python-version /opt/ocfweb/
RUN --mount=from=uv,source=/uv,target=/bin/uv \
    --mount=type=cache,target=/root/.cache/uv \
    uv python install --no-bin \
    && uv sync --locked --no-dev

ENV PATH="/opt/ocfweb/venv/bin:$PATH"

COPY bootstrap-scss /opt/ocfweb/bootstrap-scss/
COPY manage.py /opt/ocfweb/
COPY ocfweb /opt/ocfweb/ocfweb/
COPY conf /etc/ocfweb/
ENV MATPLOTLIBRC /etc/ocfweb

# Kubernetes will set this to 0, but we set it to 1 in case staff run this
# locally to prevent ocflib report emails.
ENV OCFWEB_TESTING 1

COPY certs/pubkey*.crt /usr/local/share/ca-certificates/
RUN update-ca-certificates
ENV REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt

CMD ["runsvdir", "/opt/ocfweb/services"]

##########
# static #
##########

FROM base AS static

RUN /opt/ocfweb/venv/bin/pysassc -I /opt/ocfweb/bootstrap-scss/assets/stylesheets /opt/ocfweb/ocfweb/static/scss/site.scss /opt/ocfweb/ocfweb/static/scss/site.scss.css
RUN find /opt/ocfweb/ocfweb/ \( -name '*.js' -o -name '*.css' \) -exec yui-compressor -o {} {} \;
RUN mkdir /opt/ocfweb/static
ENV OCFWEB_STATIC_ROOT /opt/ocfweb/static
RUN /opt/ocfweb/venv/bin/python /opt/ocfweb/manage.py collectstatic --noinput

COPY services/static /opt/ocfweb/services/static
RUN chown -R nobody:nogroup /opt/ocfweb/services

USER nobody

#######
# web #
#######

FROM base as web

COPY services/web /opt/ocfweb/services/
RUN chown -R nobody:nogroup /opt/ocfweb/services
RUN ln -s /etc/ocfweb/ucbldap.passwd /etc/ucbldap.passwd

USER nobody

##########
# worker #
##########

FROM base as worker

COPY services/worker /opt/ocfweb/services/worker
RUN chown -R nobody:nogroup /opt/ocfweb/services

USER nobody

# vim: ft=Dockerfile
