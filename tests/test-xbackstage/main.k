import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.io.upbound.platform.aws.v1alpha1 as platformawsv1alpha1
import models.io.upbound.aws.eks.v1beta2 as eksv1beta2

import resources
import conditions

_spec = metav1alpha1.CompositionTest {
    spec = {
        compositionPath: "apis/xbackstages/composition.yaml"
        xrPath: "examples/xbackstage/example.yaml"
        xrdPath: "apis/xbackstages/definition.yaml"
        timeoutSeconds: 60
        validate: False
    }
}

_test1 = metav1alpha1.CompositionTest {
    metadata.name: "create-xeks"
    **_spec
    spec.assertResources: [
        resources._xeks
        resources._xnetwork
        resources._xeksUsageXnetwork
    ]
}

_test2 = metav1alpha1.CompositionTest {
    metadata.name: "lb-create"
    **_spec
    # Observed resources need a name: the render harness looks them up by name
    # and ignores any it can't find.
    spec.observedResources: [
         platformawsv1alpha1.XEKS{
            **resources._xeks
            metadata.name = "solution-idp-xeks"
            status: {
                conditions: conditions._readyConditions
            }
        }
        platformawsv1alpha1.XNetwork{
            **resources._xnetwork
            metadata.name = "solution-idp-xnetwork"
            status: {
                vpcId: "test123"
                conditions: conditions._readyConditions
            }
        }
    ]
    spec.extraResources: [
         eksv1beta2.Cluster{
            metadata: {
                name: "uptest"
                labels: {
                    "crossplane.io/composite": "solution-idp"
                }
            }
            spec: {
                forProvider: {
                    region: "test"
                }
            }
        }
    ]
    spec.assertResources: _test1.spec.assertResources + [
        resources._lbcontoller
        resources._lbcontrollerUsagePi
        resources._lbcontrollerPi
    ]
}

_test3 = metav1alpha1.CompositionTest {
    metadata.name: "certmanager-create"
    **_spec
    spec.observedResources: _test2.spec.observedResources + [
        helmv1beta1.Release {
            **resources._lbcontoller
            metadata.name = "solution-idp-lb-controller"
            status: {
                conditions: conditions._readyConditions
                atProvider: {
                    state: "deployed"
                }
            }
        }
    ]
    spec.extraResources: _test2.spec.extraResources
    spec.assertResources: _test2.spec.assertResources + [
        resources._certmanager
    ]
}

_test4: metav1alpha1.CompositionTest {
    metadata.name: "ingress-create"
    **_spec
    spec.observedResources: _test3.spec.observedResources + [
        helmv1beta1.Release {
            **resources._certmanager
            metadata.name = "solution-idp-cert-manager"
            status: {
                conditions: conditions._readyConditions
                atProvider: {
                    state: "deployed"
                }
            }
        }
    ]
    spec.extraResources: _test3.spec.extraResources
    spec.assertResources: _test3.spec.assertResources + [
        resources._ingress
        resources._ingressUsageLb
    ]
}

_test5: metav1alpha1.CompositionTest {
    metadata.name: "externaldns-create"
    **_spec
    spec.observedResources: _test4.spec.observedResources + [
        helmv1beta1.Release {
            **resources._ingress
            metadata.name = "solution-idp-ingress"
            status: {
                conditions: conditions._readyConditions
                atProvider: {
                    state: "deployed"
                }
            }
        }
    ]
    spec.extraResources: _test4.spec.extraResources
    spec.assertResources: _test4.spec.assertResources + [
        resources._externaldns
    ]
}

_test6: metav1alpha1.CompositionTest {
    metadata.name: "externaldns-create"
    **_spec
    spec.observedResources: _test5.spec.observedResources + [
        helmv1beta1.Release {
            **resources._externaldns
            metadata.name = "solution-idp-external-dns"
            status: {
                conditions: conditions._readyConditions
                atProvider: {
                    state: "deployed"
                }
            }
        }
    ]
    spec.extraResources: _test5.spec.extraResources
    spec.assertResources: _test5.spec.assertResources + [
        resources._backstage
    ]
}

_test7: metav1alpha1.CompositionTest {
    metadata.name: "backstage-no-postgresql-persistence"
    spec = {
        compositionPath: _spec.spec.compositionPath
        xrdPath: _spec.spec.xrdPath
        timeoutSeconds: _spec.spec.timeoutSeconds
        validate: False
        xr: {
            apiVersion: "sa.upbound.io/v1alpha1"
            kind: "XBackstage"
            metadata.name: "solution-idp"
            spec.parameters: {
                id: "solution-idp-non-prod-frontend"
                region: "us-west-2"
                deletionPolicy: "Delete"
                providerConfigName: "default"
                ingress: {
                    enabled: True
                    host: "backstage-solution-idp.upboundrocks.cloud"
                    clusterIssuer: "letsencrypt-prod"
                    className: "nginx"
                }
                replicas: 1
                image: {
                    registry: "xpkg.upbound.io"
                    repository: "upbound/backstage"
                    tag: "v0.1.0"
                }
                config: {}
                postgresql.persistence.enabled: False
                infrastructure: {
                    ingressNginx.enabled: True
                    certManager.enabled: True
                    lbController.enabled: True
                    externalDNS: {
                        enabled: True
                        route53ZoneId: "Z0115025YFQ7ZQF6BJ6N"
                    }
                    eks: {
                        enabled: True
                        accessConfig: {
                            bootstrapClusterCreatorAdminPermissions: True
                            authenticationMode: "API"
                        }
                        iam.principalArn: "arn:aws:iam::123456789012:role/admin"
                        version: "1.34"
                        nodes: {
                            count: 1
                            instanceType: "t3.small"
                        }
                    }
                }
            }
        }
        observedResources: _test6.spec.observedResources
        extraResources: _test6.spec.extraResources
        assertResources: [
            resources._backstageNoPgPersistence
        ]
    }
}

items = [_test1, _test2, _test3, _test4, _test5, _test6, _test7]
