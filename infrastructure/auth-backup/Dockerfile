FROM alpine:3.22
RUN apk add --no-cache sqlite tzdata openssl tar gzip
COPY backup.sh /usr/local/bin/backup.sh
RUN chmod 0755 /usr/local/bin/backup.sh
USER 1000:1000
ENTRYPOINT ["/usr/local/bin/backup.sh"]
