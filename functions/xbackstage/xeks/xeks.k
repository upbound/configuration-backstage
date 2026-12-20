import models.io.upbound.platform.aws.v1alpha1 as awsv1alpha1
import models.io.crossplane.apiextensions.v1alpha1 as apiextensionsv1alpha1
import utils

xeks = lambda config: XEKS -> any {
    """
   Creates an AWS EKS Cluster with Network.
   """
    [
        awsv1alpha1.XNetwork {
            metadata: utils._metadata("xnetwork")
            spec: {
                parameters: {
                    deletionPolicy: config.deletionPolicy
                    id: config.id
                    providerConfigName: config.providerConfigName
                    region: config.region
                    subnets: config.subnets
                    vpcCidrBlock: config.vpcCidrBlock
                }
            }
        }

        awsv1alpha1.XEKS {
            metadata: utils._metadata("xeks")
            spec: {
                parameters: {
                    accessConfig: config.accessConfig
                    deletionPolicy: config.deletionPolicy
                    iam: config.iam
                    id: config.id
                    nodes: config.nodes
                    providerConfigName: config.providerConfigName
                    region: config.region
                    version: config.version
                }
                writeConnectionSecretToRef: {
                    name: config.uid
                    namespace: "crossplane-system"
                }
            }
        }

        # Keep the network until the cluster is deleted: without its routes
        # the nodes lose AWS API access, so in-cluster controllers can't
        # clean up (e.g. the ingress NLB).
        apiextensionsv1alpha1.Usage {
            metadata: utils._metadata("xeks-usage-xnetwork")
            spec: {
                replayDeletion: True
                by: {
                    apiVersion: "aws.platform.upbound.io/v1alpha1"
                    kind: "XEKS"
                    resourceSelector: {
                        matchControllerRef: True
                    }
                }
                of: {
                    apiVersion: "aws.platform.upbound.io/v1alpha1"
                    kind: "XNetwork"
                    resourceSelector: {
                        matchControllerRef: True
                    }
                }
            }
        }
    ]
}
