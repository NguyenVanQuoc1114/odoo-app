pipeline {
    agent {
        kubernetes {
            yaml """
apiVersion: v1
kind: Pod
metadata:
  labels:
    app: odoo-devsecops-agent
spec:
  containers:
    - name: jnlp
      env:
        - name: HTTP_PROXY
          value: "${params.SQUID_PROXY_URL ?: 'http://10.0.14.82:3128'}"
        - name: HTTPS_PROXY
          value: "${params.SQUID_PROXY_URL ?: 'http://10.0.14.82:3128'}"
        - name: NO_PROXY
          value: "localhost,127.0.0.1,10.0.0.0/16,10.42.0.0/16,10.43.0.0/16,.cluster.local,.svc"
        - name: http_proxy
          value: "${params.SQUID_PROXY_URL ?: 'http://10.0.14.82:3128'}"
        - name: https_proxy
          value: "${params.SQUID_PROXY_URL ?: 'http://10.0.14.82:3128'}"
        - name: no_proxy
          value: "localhost,127.0.0.1,10.0.0.0/16,10.42.0.0/16,10.43.0.0/16,.cluster.local,.svc"
    - name: gitleaks
      image: zricethezav/gitleaks:latest
      command: ["sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 64Mi
        limits:
          cpu: 500m
          memory: 256Mi
    - name: sonar
      image: sonarsource/sonar-scanner-cli:latest
      command: ["sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 128Mi
        limits:
          cpu: 1000m
          memory: 1Gi
    - name: checkov
      image: bridgecrew/checkov:latest
      command: ["sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 128Mi
        limits:
          cpu: 1000m
          memory: 1Gi
    - name: kaniko
      image: gcr.io/kaniko-project/executor:debug
      command: ["/busybox/sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 50m
          memory: 128Mi
        limits:
          cpu: 1500m
          memory: 2Gi
    - name: trivy
      image: aquasec/trivy:latest
      command: ["sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 128Mi
        limits:
          cpu: 1000m
          memory: 1Gi
    - name: crane
      image: gcr.io/go-containerregistry/crane:debug
      command: ["/busybox/sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 64Mi
        limits:
          cpu: 500m
          memory: 256Mi
    - name: helm
      image: alpine/k8s:1.31.2
      command: ["sh", "-c"]
      args: ["sleep 99d"]
      resources:
        requests:
          cpu: 25m
          memory: 64Mi
        limits:
          cpu: 500m
          memory: 256Mi
"""
        }
    }

    parameters {
        choice(name: 'DEPLOY_ENV', choices: ['prod', 'dev'], description: 'Target environment (values-prod.yaml or values-dev.yaml)')
        string(name: 'DEPLOY_NAMESPACE', defaultValue: 'odoo', description: 'Target Kubernetes namespace for Helm deployment')
        string(name: 'DOCKERHUB_REPO', defaultValue: 'hqqviet/odoo-app', description: 'Docker Hub repository (username/image)')
        string(name: 'SQUID_PROXY_URL', defaultValue: 'http://10.0.14.82:3128', description: 'Squid proxy URL for private-subnet worker nodes')
        string(name: 'INGRESS_HOST', defaultValue: '', description: 'Optional Ingress host override (e.g. odoo.k8s.yourdomain.com); leave empty to use values file')
        string(name: 'SONAR_SERVER', defaultValue: 'SonarQube', description: 'SonarQube server name configured in Jenkins')
        booleanParam(name: 'RUN_QUALITY_GATE', defaultValue: false, description: 'Wait for SonarQube Quality Gate result')
        booleanParam(name: 'SKIP_DEPLOY', defaultValue: false, description: 'Skip Helm deployment stage')
    }

    environment {
        CHART_PATH      = 'helm/odoo-app'
        IMAGE_TAR_PATH  = 'odoo-app-image.tar'
        SQUID_PROXY_URL = "${params.SQUID_PROXY_URL}"
        SQUID_NO_PROXY  = 'localhost,127.0.0.1,10.0.0.0/16,10.42.0.0/16,10.43.0.0/16,.cluster.local,.svc'
        HTTP_PROXY      = "${params.SQUID_PROXY_URL}"
        HTTPS_PROXY     = "${params.SQUID_PROXY_URL}"
        NO_PROXY        = 'localhost,127.0.0.1,10.0.0.0/16,10.42.0.0/16,10.43.0.0/16,.cluster.local,.svc'
        http_proxy      = "${params.SQUID_PROXY_URL}"
        https_proxy     = "${params.SQUID_PROXY_URL}"
        no_proxy        = 'localhost,127.0.0.1,10.0.0.0/16,10.42.0.0/16,10.43.0.0/16,.cluster.local,.svc'
        DOCKERHUB_CREDS = credentials('dockerhub-creds')
        KUBECONFIG_FILE = credentials('rke2-kubeconfig')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    env.GIT_COMMIT_SHORT = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()
                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_COMMIT_SHORT}"
                    env.FULL_IMAGE = "docker.io/${params.DOCKERHUB_REPO}:${env.IMAGE_TAG}"
                    env.LATEST_IMAGE = "docker.io/${params.DOCKERHUB_REPO}:latest"
                    echo "Building image: ${env.FULL_IMAGE} (env: ${params.DEPLOY_ENV}, ns: ${params.DEPLOY_NAMESPACE})"
                }
            }
        }

        stage('Secret Scan (Gitleaks)') {
            steps {
                container('gitleaks') {
                    sh '''
                        gitleaks detect \
                          --source . \
                          --report-format json \
                          --report-path gitleaks-report.json \
                          --redact \
                          --verbose
                    '''
                }
            }
        }

        stage('SAST & Code Quality (SonarQube)') {
            steps {
                container('sonar') {
                    withSonarQubeEnv("${params.SONAR_SERVER}") {
                        sh '''
                            sonar-scanner \
                              -Dsonar.projectKey=odoo-app \
                              -Dsonar.sources=addons,config \
                              -Dsonar.exclusions="**/helm/**,**/*.json"
                        '''
                    }
                }
            }
        }

        stage('Quality Gate') {
            when {
                expression { return params.RUN_QUALITY_GATE }
            }
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Helm Lint & IaC Scan (Checkov)') {
            steps {
                container('helm') {
                    sh '''
                        helm lint "${CHART_PATH}" -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml"
                        mkdir -p .rendered-manifests
                        helm template odoo-app "${CHART_PATH}" \
                          --namespace "${DEPLOY_NAMESPACE}" \
                          -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml" \
                          > .rendered-manifests/manifests.yaml
                    '''
                }
                container('checkov') {
                    sh '''
                        checkov -f Dockerfile -f .rendered-manifests/manifests.yaml \
                          --output cli --output json --output-file-path . \
                          --soft-fail
                    '''
                }
            }
        }

        stage('Build Image (Kaniko)') {
            steps {
                container('kaniko') {
                    sh '''
                        /kaniko/executor \
                          --context "${PWD}" \
                          --dockerfile "${PWD}/Dockerfile" \
                          --destination "${FULL_IMAGE}" \
                          --build-arg "http_proxy=${SQUID_PROXY_URL}" \
                          --build-arg "https_proxy=${SQUID_PROXY_URL}" \
                          --build-arg "HTTP_PROXY=${SQUID_PROXY_URL}" \
                          --build-arg "HTTPS_PROXY=${SQUID_PROXY_URL}" \
                          --build-arg "no_proxy=${SQUID_NO_PROXY}" \
                          --build-arg "NO_PROXY=${SQUID_NO_PROXY}" \
                          --no-push \
                          --tar-path "${PWD}/${IMAGE_TAR_PATH}"
                    '''
                }
            }
        }

        stage('Container Vulnerability Scan (Trivy)') {
            steps {
                container('trivy') {
                    sh '''
                        trivy image \
                          --input "${IMAGE_TAR_PATH}" \
                          --format json \
                          --output trivy-report.json || true

                        trivy image \
                          --input "${IMAGE_TAR_PATH}" \
                          --exit-code 1 \
                          --severity CRITICAL,HIGH \
                          --ignore-unfixed
                    '''
                }
            }
        }

        stage('Push to Docker Hub (Crane)') {
            steps {
                container('crane') {
                    sh '''
                        crane auth login docker.io -u "${DOCKERHUB_CREDS_USR}" -p "${DOCKERHUB_CREDS_PSW}"
                        crane push "${IMAGE_TAR_PATH}" "${FULL_IMAGE}"
                        crane tag "${FULL_IMAGE}" latest
                    '''
                }
            }
        }

        stage('Deploy with Helm') {
            when {
                expression { return !params.SKIP_DEPLOY }
            }
            steps {
                container('helm') {
                    sh '''
                        unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy
                        INGRESS_ARGS=""
                        if [ -n "${INGRESS_HOST}" ]; then
                            INGRESS_ARGS="--set ingress.hosts[0].host=${INGRESS_HOST} --set ingress.tls[0].hosts[0]=${INGRESS_HOST}"
                        fi

                        helm upgrade --install odoo-app "${CHART_PATH}" \
                          --kubeconfig "${KUBECONFIG_FILE}" \
                          --namespace "${DEPLOY_NAMESPACE}" \
                          --create-namespace \
                          -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml" \
                          --set odoo.image.repository="docker.io/${DOCKERHUB_REPO}" \
                          --set odoo.image.tag="${IMAGE_TAG}" \
                          --set global.storageClass="longhorn" \
                          --set ingress.className="cilium" \
                          ${INGRESS_ARGS} \
                          --wait \
                          --timeout 5m

                        kubectl --kubeconfig "${KUBECONFIG_FILE}" rollout status deployment/odoo-app-odoo -n "${DEPLOY_NAMESPACE}" --timeout=3m
                        kubectl --kubeconfig "${KUBECONFIG_FILE}" get pods,pvc,ingress -n "${DEPLOY_NAMESPACE}"
                    '''
                }
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: '*report*.json,results_json.json', allowEmptyArchive: true
            sh '''
                rm -f "${IMAGE_TAR_PATH}" 2>/dev/null || true
                rm -rf .rendered-manifests 2>/dev/null || true
            '''
        }
    }
}
