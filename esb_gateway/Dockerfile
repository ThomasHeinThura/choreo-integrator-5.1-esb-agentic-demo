FROM wso2/wso2mi:4.7.0

USER root
RUN mkdir -p /home/wso2carbon/wso2mi-4.7.0/repository/deployment/server/synapse-configs/default/api \
    && chown -R wso2carbon:wso2 /home/wso2carbon/wso2mi-4.7.0/repository/deployment/server/synapse-configs/default/api

COPY --chown=wso2carbon:wso2 apis/*.xml /home/wso2carbon/wso2mi-4.7.0/repository/deployment/server/synapse-configs/default/api/
COPY --chown=wso2carbon:wso2 entrypoint.sh /home/wso2carbon/icp-entrypoint.sh
RUN chmod +x /home/wso2carbon/icp-entrypoint.sh

USER wso2carbon

HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=8 \
    CMD curl -sf http://localhost:8290/esb/v1/health || exit 1

ENTRYPOINT ["/home/wso2carbon/icp-entrypoint.sh"]
