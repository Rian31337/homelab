FROM alpine:3.22
RUN apk add --no-cache sqlite tzdata
COPY backup.sh /usr/local/bin/backup.sh
RUN chmod 0755 /usr/local/bin/backup.sh
# Same uid/gid as the 2FAuth container - owner of /app/2fauth/data.
USER 1000:1000
ENTRYPOINT ["/usr/local/bin/backup.sh"]
