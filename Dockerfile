FROM ruby:3.4.13

# Install additional packages
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    calibre \
    curl \
    default-mysql-client \
    libvips \
    shared-mime-info \
    tini \
    zip && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /otwa

# Install ruby packages
RUN gem install bundler -v 2.6.9

COPY otwa/Gemfile .
COPY otwa/Gemfile.lock .

RUN bundle install

ADD --exclude=otwa/.git otwa /otwa
COPY entrypoint.sh /bin/entrypoint.sh

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=10s --start-period=120s --retries=3 \
    CMD curl -fsSL http://localhost:3000/ || exit 1

# tini forwards signals to the server and workers and reaps zombies
ENTRYPOINT ["/usr/bin/tini", "-g", "--"]
CMD [ "bash", "/bin/entrypoint.sh" ]
