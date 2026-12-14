pipeline {
    agent any

    parameters {
        choice(name: 'DEPLOY_ENV', choices: ['dev', 'prod'], description: 'Target environment (values-dev.yaml or values-prod.yaml)')
        string(name: 'DOCKERHUB_REPO', defaultValue: 'your-dockerhub-user/odoo-app', description: 'Docker Hub repository (username/image)')
        string(name: 'SONAR_SERVER', defaultValue: 'SonarQube', description: 'SonarQube server name configured in Jenkins')
        booleanParam(name: 'RUN_QUALITY_GATE', defaultValue: false, description: 'Wait for SonarQube Quality Gate result')
        booleanParam(name: 'SKIP_DEPLOY', defaultValue: false, description: 'Skip Helm deployment stage')
    }

    environment {
        CHART_PATH       = 'helm/odoo-app'
        DOCKERHUB_CREDS  = credentials('dockerhub-creds')
        KUBECONFIG_FILE  = credentials('rke2-kubeconfig')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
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
                    echo "Building image: ${env.FULL_IMAGE} (env: ${params.DEPLOY_ENV})"
                }
            }
        }

        stage('Secret Scan (Gitleaks)') {
            steps {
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

        stage('SAST & Code Quality (SonarQube)') {
            steps {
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
                sh '''
                    helm lint "${CHART_PATH}" -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml"
                    mkdir -p .rendered-manifests
                    helm template odoo-app "${CHART_PATH}" \
                      -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml" \
                      > .rendered-manifests/manifests.yaml

                    if command -v checkov >/dev/null 2>&1; then
                        checkov -f Dockerfile -f .rendered-manifests/manifests.yaml \
                          --output cli --output json --output-file-path . \
                          --soft-fail
                    else
                        docker run --rm -v "${PWD}:/src" bridgecrew/checkov:latest \
                          -f /src/Dockerfile -f /src/.rendered-manifests/manifests.yaml \
                          --output cli --output json --output-file-path /src \
                          --soft-fail
                    fi
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                sh '''
                    docker build -t "${FULL_IMAGE}" -t "${LATEST_IMAGE}" .
                '''
            }
        }

        stage('Container Vulnerability Scan (Trivy)') {
            steps {
                sh '''
                    trivy image \
                      --format json \
                      --output trivy-report.json \
                      "${FULL_IMAGE}" || true

                    trivy image \
                      --exit-code 1 \
                      --severity CRITICAL,HIGH \
                      --ignore-unfixed \
                      "${FULL_IMAGE}"
                '''
            }
        }

        stage('Push to Docker Hub') {
            steps {
                sh '''
                    echo "${DOCKERHUB_CREDS_PSW}" | docker login docker.io -u "${DOCKERHUB_CREDS_USR}" --password-stdin
                    docker push "${FULL_IMAGE}"
                    docker push "${LATEST_IMAGE}"
                '''
            }
        }

        stage('Deploy with Helm') {
            when {
                expression { return !params.SKIP_DEPLOY }
            }
            steps {
                sh '''
                    export KUBECONFIG="${KUBECONFIG_FILE}"
                    NAMESPACE="odoo-${DEPLOY_ENV}"

                    helm upgrade --install odoo-app "${CHART_PATH}" \
                      --namespace "${NAMESPACE}" \
                      --create-namespace \
                      -f "${CHART_PATH}/values-${DEPLOY_ENV}.yaml" \
                      --set odoo.image.repository="docker.io/${DOCKERHUB_REPO}" \
                      --set odoo.image.tag="${IMAGE_TAG}" \
                      --wait \
                      --timeout 5m

                    kubectl rollout status deployment/odoo-app-odoo -n "${NAMESPACE}" --timeout=3m
                    kubectl get pods,pvc,ingress -n "${NAMESPACE}"
                '''
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: '*report*.json,results_json.json', allowEmptyArchive: true
            sh '''
                docker logout docker.io >/dev/null 2>&1 || true
                docker rmi "${FULL_IMAGE}" "${LATEST_IMAGE}" >/dev/null 2>&1 || true
                rm -rf .rendered-manifests
            '''
        }
    }
}
