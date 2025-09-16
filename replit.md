# DevOps Microservices Project

## Overview
A comprehensive DevOps project implementing AWS infrastructure automation for microservices application with complete CI/CD pipeline, monitoring, and containerization.

## Architecture
- **Infrastructure**: AWS VPC, EC2, RDS provisioned with Terraform
- **Applications**: Two Python microservices (User Service, Order Service)
- **Containerization**: Docker with docker-compose for local development
- **CI/CD**: Jenkins pipeline with automated deployment
- **Monitoring**: Prometheus + Grafana stack
- **Database**: MySQL RDS with proper networking

## Recent Changes
- Project initialized on September 16, 2025
- Python 3.11 environment configured
- Complete project structure planned

## User Preferences
- Production-ready, modular code with comments
- Step-by-step documentation and explanations
- Clean folder structure following DevOps best practices
- Comprehensive testing and validation

## Project Structure
```
├── infrastructure/          # Terraform modules and configurations
├── services/               # Python microservices
├── docker/                 # Docker configurations
├── ci-cd/                  # Jenkins and GitHub Actions pipelines
├── monitoring/             # Prometheus and Grafana configs
├── tests/                  # Unit and integration tests
└── docs/                   # Documentation and architecture diagrams
```