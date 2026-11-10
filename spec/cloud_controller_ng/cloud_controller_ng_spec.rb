# frozen_string_literal: true

require 'rspec'
require 'bosh/template/test'
require 'yaml'
require 'json'

module Bosh
  module Template
    module Test
      describe 'cloud_controller_ng job template rendering' do
        let(:release_path) { File.join(File.dirname(__FILE__), '../..') }
        let(:release) { ReleaseDir.new(release_path) }
        let(:job) { release.job('cloud_controller_ng') }

        let(:merged_manifest_properties) do
          {
            'app_domains' =>
              ['brook-sentry.capi.land',
               { 'internal' => true, 'name' => 'foo.brook-sentry.capi.land' }],
            'app_ssh' =>
              { 'host_key_fingerprint' =>
                '((diego_ssh_proxy_host_key.public_key_fingerprint))' },
            'cc' =>
              { 'buildpacks' =>
                { 'blobstore_type' => 'storage-cli',
                  'blobstore_provider' => 'azurebs' },
                'diego' =>
                {
                  'file_server_url' => 'http://somewhere'
                },
                'database_encryption' =>
                  { 'skip_validation' => false,
                    'current_key_label' => 'encryption_key_0',
                    'keys' => { 'encryption_key_0' => '((cc_db_encryption_key))' } },
                'db_encryption_key' => '((cc_db_encryption_key))',
                'default_app_memory' => 256,
                'default_running_security_groups' =>
                  %w[public_networks dns load_balancer],
                'default_staging_security_groups' => %w[public_networks dns],
                'droplets' =>
                  { 'blobstore_type' => 'storage-cli',
                    'blobstore_provider' => 'azurebs' },
                'experimental' => {},
                'install_buildpacks' =>
                  [{ 'name' => 'staticfile_buildpack', 'package' => 'staticfile-buildpack' },
                   { 'name' => 'java_buildpack', 'package' => 'java-buildpack' },
                   { 'name' => 'ruby_buildpack', 'package' => 'ruby-buildpack' },
                   { 'name' => 'dotnet_core_buildpack', 'package' => 'dotnet-core-buildpack' },
                   { 'name' => 'nodejs_buildpack', 'package' => 'nodejs-buildpack' },
                   { 'name' => 'go_buildpack', 'package' => 'go-buildpack' },
                   { 'name' => 'python_buildpack', 'package' => 'python-buildpack' },
                   { 'name' => 'php_buildpack', 'package' => 'php-buildpack' },
                   { 'name' => 'binary_buildpack', 'package' => 'binary-buildpack' }],
                'mutual_tls' =>
                  { 'ca_cert' => '((service_cf_internal_ca.certificate))',
                    'private_key' => '((cc_tls.private_key))',
                    'public_cert' => '((cc_tls.certificate))' },
                'packages' =>
                  { 'blobstore_type' => 'storage-cli',
                    'blobstore_provider' => 'azurebs' },
                'rate_limiter' => {},
                'resource_pool' =>
                  { 'blobstore_type' => 'storage-cli',
                    'blobstore_provider' => 'azurebs' },
                'security_group_definitions' =>
                  [{ 'name' => 'public_networks',
                     'rules' =>
                      [{ 'destination' => '0.0.0.0-9.255.255.255', 'protocol' => 'all' },
                       { 'destination' => '11.0.0.0-169.253.255.255', 'protocol' => 'all' },
                       { 'destination' => '169.255.0.0-172.15.255.255', 'protocol' => 'all' },
                       { 'destination' => '172.32.0.0-192.167.255.255', 'protocol' => 'all' },
                       { 'destination' => '192.169.0.0-255.255.255.255', 'protocol' => 'all' }] },
                   { 'name' => 'dns',
                     'rules' =>
                       [{ 'destination' => '0.0.0.0/0', 'ports' => '53', 'protocol' => 'tcp' },
                        { 'destination' => '0.0.0.0/0', 'ports' => '53', 'protocol' => 'udp' }] },
                   { 'name' => 'load_balancer',
                     'rules' => [{ 'destination' => '10.244.0.34', 'protocol' => 'all' }] }],
                'stacks' =>
                  [{ 'description' => 'Cloud Foundry Linux-based filesystem',
                     'name' => 'cflinuxfs4' }],
                'temporary_enable_v2' => false },
            'ccdb' =>
              { 'databases' => [{ 'name' => 'cloud_controller', 'tag' => 'cc' }],
                'db_scheme' => 'mysql',
                'port' => 3306,
                'roles' =>
                  [{ 'name' => 'cloud_controller',
                     'password' => '((cc_database_password))',
                     'tag' => 'admin' }] },
            'router' => { 'route_services_secret' => '((router_route_services_secret))' },
            'routing_api' => { 'enabled' => true },
            'ssl' => { 'skip_cert_verify' => true },
            'system_domain' => 'brook-sentry.capi.land',
            'uaa' =>
              { 'ca_cert' => '((uaa_ca.certificate))',
                'clients' =>
                  { 'cc-service-dashboards' =>
                    { 'secret' => '((uaa_clients_cc-service-dashboards_secret))' },
                    'cc_routing' => { 'secret' => '((uaa_clients_cc-routing_secret))' },
                    'cc_service_key_client' =>
                      { 'secret' => '((uaa_clients_cc_service_key_client_secret))' },
                    'cloud_controller_username_lookup' =>
                      { 'secret' => '((uaa_clients_cloud_controller_username_lookup_secret))' } },
                'url' => 'https://uaa.brook-sentry.capi.land' }
          }
        end

        let(:db_link) do
          Link.new(name: 'database', instances: [LinkInstance.new(address: 'some-other-database-address')])
        end

        let(:links) { [db_link] }

        describe 'config/cloud_controller_ng.yml' do
          let(:template) { job.template('config/cloud_controller_ng.yml') }

          it 'renders an unlimited service account creation budget by default' do
            result = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
            expect(result['service_account_creation_limit']).to eq(-1)
          end

          it 'renders the runtime gate without introducing a router contract property' do
            merged_manifest_properties['cc']['service_accounts'] = { 'runtime_contract_version' => 2 }
            result = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
            expect(result['service_account_runtime_contract_version']).to eq(2)
            expect(result).not_to have_key('service_account_router_contract_version')
            properties = YAML.safe_load(File.read(File.join(release_path, 'jobs/cloud_controller_ng/spec')))['properties']
            expect(properties).not_to have_key('cc.service_accounts.router_contract_version')
          end

          it 'renders the foundation-wide non-admin service account creation budget' do
            merged_manifest_properties['cc']['service_accounts'] = { 'creation_limit' => 25 }
            result = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
            expect(result['service_account_creation_limit']).to eq(25)
          end

          it 'renders explicit service account gates and discovery without exposing management credentials' do
            merged_manifest_properties['cc']['service_accounts'] = {
              'provisioning_enabled' => true, 'runtime_enabled' => true,
              'token_endpoint' => 'https://uaa.example.test/oauth/token/mtls'
            }
            result = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
            expect(result['service_account_provisioning_enabled']).to be(true)
            expect(result['service_account_runtime_enabled']).to be(true)
            expect(result['service_account_token_endpoint']).to eq('https://uaa.example.test/oauth/token/mtls')
            expect(result).not_to have_key('service_account_provisioning')
          end

          it 'creates the cloud_controller_ng.yml config file' do
            expect do
              YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
            end.not_to raise_error
          end

          describe 'app_domains' do
            it 'accepts a list of domain hashes and domain strings' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['app_domains']).to eq([
                'brook-sentry.capi.land',
                { 'internal' => true, 'name' => 'foo.brook-sentry.capi.land' }
              ])
            end

            context 'when a domain is marked internal and a router group specified' do
              before do
                merged_manifest_properties['app_domains'] = [
                  { 'internal' => true, 'name' => 'foo.brook-sentry.capi.land', 'router_group_name' => 'tcp-router' }
                ]
              end

              it 'raises an error' do
                expect do
                  YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                end.to raise_error(StandardError, 'Error for app_domains: Router groups cannot be specified for internal domains.')
              end
            end

            context 'when an entry is an array of domains' do
              before do
                merged_manifest_properties['app_domains'] = [
                  'brook-sentry.capi.land',
                  { 'internal' => true, 'name' => 'foo.brook-sentry.capi.land' },
                  [
                    { 'internal' => true, 'name' => 'bar.some.internal' },
                    'baz.capi.land'
                  ]
                ]
              end

              it 'flattens the array of domains' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['app_domains']).to eq([
                  'brook-sentry.capi.land',
                  { 'internal' => true, 'name' => 'foo.brook-sentry.capi.land' },
                  { 'internal' => true, 'name' => 'bar.some.internal' },
                  'baz.capi.land'
                ])
              end
            end
          end

          describe 'bin/blobstore_waiter.sh' do
            let(:template) { job.template('bin/blobstore_waiter.sh') }

            it 'does not wait for non-DAV blobstores' do
              rendered_template = template.render(merged_manifest_properties, consumes: links)

              expect(rendered_template).not_to include('Checking for blobstore availability')
              expect(rendered_template).not_to include('blobstore.service.cf.internal')
            end

            it 'waits for the internal singleton DAV blobstore endpoint' do
              merged_manifest_properties['cc']['buildpacks']['blobstore_provider'] = 'dav'
              merged_manifest_properties['cc']['buildpacks']['connection_config'] = {
                'private_endpoint' => 'https://blobstore.service.cf.internal:4443'
              }

              rendered_template = template.render(merged_manifest_properties, consumes: links)

              expect(rendered_template).to include('Checking for blobstore availability')
              expect(rendered_template).to include('try_to_curl "https://blobstore.service.cf.internal:4443" $max_attempts $sleep_length')
            end

            it 'waits for the configured internal singleton DAV blobstore hostname' do
              merged_manifest_properties['blobstore'] = {
                'internal_hostname' => 'blobstore.service.custom.internal'
              }
              merged_manifest_properties['cc']['buildpacks']['blobstore_provider'] = 'dav'
              merged_manifest_properties['cc']['buildpacks']['connection_config'] = {
                'private_endpoint' => 'https://blobstore.service.custom.internal:4443'
              }

              rendered_template = template.render(merged_manifest_properties, consumes: links)

              expect(rendered_template).to include('Checking for blobstore availability')
              expect(rendered_template).to include('try_to_curl "https://blobstore.service.custom.internal:4443" $max_attempts $sleep_length')
            end

            it 'does not wait for an external DAV blobstore endpoint' do
              merged_manifest_properties['cc']['buildpacks']['blobstore_provider'] = 'dav'
              merged_manifest_properties['cc']['buildpacks']['connection_config'] = {
                'private_endpoint' => 'https://external-blobstore.example.com:4443'
              }

              rendered_template = template.render(merged_manifest_properties, consumes: links)

              expect(rendered_template).not_to include('Checking for blobstore availability')
              expect(rendered_template).not_to include('external-blobstore.example.com:4443')
            end
          end

          describe 'database_encryption block' do
            context 'when the database_encryption block is not present' do
              before do
                merged_manifest_properties['cc'].delete('database_encryption')
              end

              it 'does not raise an error' do
                expect(merged_manifest_properties['cc']['database_encryption']).to be_nil

                expect do
                  YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                end.not_to raise_error
              end
            end

            context 'when the "current_encryption_key_label" is not found in the "keys" map' do
              before do
                merged_manifest_properties['cc']['database_encryption']['current_key_label'] = 'encryption_key_label_not_here_anymore'
              end

              context 'when the skip validation property is false' do
                it 'raises an error' do
                  expect do
                    YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                  end.to raise_error(
                    StandardError,
                    "Error for database_encryption: 'current_key_label' set to 'encryption_key_label_not_here_anymore', but not present in 'keys' map."
                  )
                end
              end

              context 'when the skip validation property is true' do
                before do
                  merged_manifest_properties['cc']['database_encryption']['skip_validation'] = true
                end

                it 'does not raise an error' do
                  expect do
                    YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                  end.not_to raise_error
                end
              end
            end

            context 'when the database_encryption.keys block is an array with secrets' do
              before do
                merged_manifest_properties['cc']['database_encryption']['keys'] = [
                  {
                    'encryption_key' => 'blah',
                    'label' => 'encryption_key_0',
                    'active' => true
                  },
                  {
                    'encryption_key' => 'other_key',
                    'label' => 'encryption_key_1',
                    'active' => false
                  }
                ]
              end

              it 'converts the array into the expected format (hash)' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['database_encryption']['keys']).to eq({
                                                                             'encryption_key_0' => 'blah',
                                                                             'encryption_key_1' => 'other_key'
                                                                           })
                expect(template_hash['database_encryption']['current_key_label']).to eq('encryption_key_0')
              end

              context 'when multiple key are marked active' do
                before do
                  merged_manifest_properties['cc']['database_encryption']['keys'] = [
                    {
                      'encryption_key' => 'blah',
                      'label' => 'encryption_key_0',
                      'active' => true
                    },
                    {
                      'encryption_key' => 'other_key',
                      'label' => 'encryption_key_1',
                      'active' => true
                    }
                  ]
                end

                it 'raises an error' do
                  expect do
                    YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                  end.to raise_error(/one key may be active/)
                end
              end
            end

            context 'when the database_encryption.keys block is a hash' do
              before do
                merged_manifest_properties['cc']['database_encryption']['keys'] = {
                  'encryption_key_0' => 'blah',
                  'encryption_key_1' => 'other_key'
                }
              end

              it 'converts the array into the expected format (hash)' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['database_encryption']['keys']).to eq({
                                                                             'encryption_key_0' => 'blah',
                                                                             'encryption_key_1' => 'other_key'
                                                                           })
              end
            end

            context 'when the database_encryption.keys block is an empty array' do
              before do
                merged_manifest_properties['cc']['database_encryption']['keys'] = []
              end

              context 'when the database_encryption.current_key_label is set' do
                it 'converts the array to an empty hash' do
                  template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                  expect(template_hash['database_encryption']['keys']).to eq({})
                  expect(template_hash['database_encryption']['current_key_label']).to be_empty
                end
              end

              context 'when the database_encryption.current_key_label is NOT set' do
                before do
                  merged_manifest_properties['cc']['database_encryption'].delete('current_key_label')
                end

                it 'converts the array to an empty hash' do
                  template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                  expect(template_hash['database_encryption']['keys']).to eq({})
                  expect(template_hash['database_encryption']['current_key_label']).to be_empty
                end
              end
            end
          end

          describe 'job priorities' do
            it 'does not include priorities by default' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['jobs']).not_to include('priorities')
            end

            context 'when specified' do
              it 'correctly renders priorities' do
                merged_manifest_properties['cc']['jobs'] = {
                  'priorities' => {
                    'super.important.job' => -10,
                    'not-so-important-job' => 10
                  }
                }
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['priorities']['super.important.job']).to eq(-10)
                expect(template_hash['jobs']['priorities']['not-so-important-job']).to eq(10)
              end
            end
          end

          describe 'telemetry logging' do
            it 'configures the default telemetry_log_path' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['telemetry_log_path']).to eq('/var/vcap/sys/log/cloud_controller_ng/telemetry.log')
            end

            context 'when disabled' do
              before do
                merged_manifest_properties['cc']['telemetry_logging_enabled'] = false
              end

              it 'omits the telemetry_log_path' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['telemetry_log_path']).to be_nil
              end
            end
          end

          context 'when rate limiting is enabled' do
            let(:self_link) do
              Link.new(name: 'cloud_controller', instances: [LinkInstance.new(address: '0.capi.service.internal')])
            end

            before do
              merged_manifest_properties['cc']['rate_limiter'] = {
                'enabled' => true,
                'general_limit' => 1000,
                'unauthenticated_limit' => 100
              }
            end

            it 'enables rate limiting' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter']['enabled']).to be(true)
            end

            it 'uses the global limits' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter']['global_general_limit']).to eq(1000)
              expect(template_hash['rate_limiter']['global_unauthenticated_limit']).to eq(100)
            end

            it 'uses the global limits as per_process limits for single instance of CC' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter']['per_process_general_limit']).to eq(1000)
              expect(template_hash['rate_limiter']['per_process_unauthenticated_limit']).to eq(100)
            end

            it 'calculates the per_process limits based on number of instances from self link' do
              self_link = Link.new(
                name: 'cloud_controller',
                instances: (1..4).map { |i| LinkInstance.new(address: "#{i}.capi.service.internal") }
              )
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter']['per_process_general_limit']).to eq(250)
              expect(template_hash['rate_limiter']['per_process_unauthenticated_limit']).to eq(25)
            end

            it 'rounds per_process limits up when calculation results in fractions' do
              self_link = Link.new(
                name: 'cloud_controller',
                instances: (1..3).map { |i| LinkInstance.new(address: "#{i}.capi.service.internal") }
              )
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter']['per_process_general_limit']).to eq(334)
              expect(template_hash['rate_limiter']['per_process_unauthenticated_limit']).to eq(34)
            end
          end

          context 'when rate limiting for v2 API is enabled' do
            let(:self_link) do
              Link.new(name: 'cloud_controller', instances: [LinkInstance.new(address: '0.capi.service.internal')])
            end

            before do
              merged_manifest_properties['cc']['rate_limiter_v2_api'] = {
                'enabled' => true,
                'general_limit' => 1000,
                'admin_limit' => 2000
              }
            end

            it 'enables v2 API rate limiting' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter_v2_api']['enabled']).to be(true)
            end

            it 'uses the global limits' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter_v2_api']['global_general_limit']).to eq(1000)
              expect(template_hash['rate_limiter_v2_api']['global_admin_limit']).to eq(2000)
            end

            it 'uses the global limits as per_process limits for single instance of CC' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter_v2_api']['per_process_general_limit']).to eq(1000)
              expect(template_hash['rate_limiter_v2_api']['per_process_admin_limit']).to eq(2000)
            end

            it 'calculates the per_process limits based on number of instances from self link' do
              self_link = Link.new(
                name: 'cloud_controller',
                instances: (1..4).map { |i| LinkInstance.new(address: "#{i}.capi.service.internal") }
              )
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter_v2_api']['per_process_general_limit']).to eq(250)
              expect(template_hash['rate_limiter_v2_api']['per_process_admin_limit']).to eq(500)
            end

            it 'rounds per_process limits up when calculation results in fractions' do
              self_link = Link.new(
                name: 'cloud_controller',
                instances: (1..3).map { |i| LinkInstance.new(address: "#{i}.capi.service.internal") }
              )
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links + [self_link]))
              expect(template_hash['rate_limiter_v2_api']['per_process_general_limit']).to eq(334)
              expect(template_hash['rate_limiter_v2_api']['per_process_admin_limit']).to eq(667)
            end
          end

          context 'when concurrency rate limiting is configured' do
            before do
              merged_manifest_properties['cc']['concurrency_rate_limiter'] = {
                'enabled' => true,
                'blocking_limit' => 20,
                'logging_limit' => 10
              }
            end

            it 'enables concurrency rate limiting' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['concurrency_rate_limiter']['enabled']).to be(true)
            end

            it 'sets blocking_limit' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['concurrency_rate_limiter']['blocking_limit']).to eq(20)
            end

            it 'sets logging_limit' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['concurrency_rate_limiter']['logging_limit']).to eq(10)
            end
          end

          describe 'enable v2 API' do
            it 'is by default false' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['temporary_enable_v2']).to be(false)
            end

            context 'when explicitly enabled' do
              before do
                merged_manifest_properties['cc']['temporary_enable_v2'] = true
              end

              it 'is true' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['temporary_enable_v2']).to be(true)
              end
            end
          end

          describe 'enable async recursive delete' do
            it 'is by default false for apps and service instances' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['temporary_enable_async_recursive_delete']['apps']).to be(false)
              expect(template_hash['temporary_enable_async_recursive_delete']['service_instances']).to be(false)
            end

            context 'when explicitly enabled for apps and service instances' do
              before do
                merged_manifest_properties['cc']['temporary_enable_async_recursive_delete'] = {
                  'apps' => true,
                  'service_instances' => true
                }
              end

              it 'is true for apps and service instances' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['temporary_enable_async_recursive_delete']['apps']).to be(true)
                expect(template_hash['temporary_enable_async_recursive_delete']['service_instances']).to be(true)
              end
            end
          end

          context 'when db connection expiration configuration is present' do
            before do
              merged_manifest_properties['ccdb']['connection_expiration_timeout'] = 3600
              merged_manifest_properties['ccdb']['connection_expiration_random_delay'] = 60
            end

            it 'sets the db expiration properties' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['db']['connection_expiration_timeout']).to eq(3600)
              expect(template_hash['db']['connection_expiration_random_delay']).to eq(60)
            end
          end

          context 'when the file_server link is present' do
            let(:links) { [db_link, file_server_link] }

            context 'when https_server_enabled is true' do
              let(:file_server_link) { Link.new(name: 'file_server', properties: { 'https_server_enabled' => true, 'https_url' => 'https://somewhere-else' }) }

              it 'uses the value of the link' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['diego']['file_server_url']).to eq('https://somewhere-else')
              end
            end

            context 'when https_server_enabled is false' do
              let(:file_server_link) { Link.new(name: 'file_server', properties: { 'https_server_enabled' => false, 'https_url' => 'https://somewhere-else' }) }

              it 'uses the value of the property' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['diego']['file_server_url']).to eq('http://somewhere')
              end
            end
          end

          context 'when the file_server link is not present' do
            it 'uses the value of the property' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['diego']['file_server_url']).to eq('http://somewhere')
            end
          end

          describe 'diego.sshd config' do
            it 'does not render sshd section when properties are not set' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['diego']['sshd']).to be_nil
            end

            context 'when SSH algorithms are configured' do
              before do
                merged_manifest_properties['cc']['diego']['sshd'] = {
                  'allowed_ciphers' => 'cipher-1,cipher-2',
                  'allowed_host_key_algorithms' => 'hostkeyalg-1,hostkeyalg-2',
                  'allowed_key_exchanges' => 'kex-1,kex-2',
                  'allowed_macs' => 'mac-1,mac-2'
                }
              end

              it 'renders the configured SSH algorithms' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['diego']['sshd']['allowed_ciphers']).to eq('cipher-1,cipher-2')
                expect(template_hash['diego']['sshd']['allowed_host_key_algorithms']).to eq('hostkeyalg-1,hostkeyalg-2')
                expect(template_hash['diego']['sshd']['allowed_key_exchanges']).to eq('kex-1,kex-2')
                expect(template_hash['diego']['sshd']['allowed_macs']).to eq('mac-1,mac-2')
              end
            end

            context 'when only some SSH algorithms are configured' do
              before do
                merged_manifest_properties['cc']['diego']['sshd'] = {
                  'allowed_ciphers' => 'cipher-1,cipher-2'
                }
              end

              it 'renders only the configured properties' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['diego']['sshd']['allowed_ciphers']).to eq('cipher-1,cipher-2')
                expect(template_hash['diego']['sshd']['allowed_host_key_algorithms']).to be_nil
                expect(template_hash['diego']['sshd']['allowed_key_exchanges']).to be_nil
                expect(template_hash['diego']['sshd']['allowed_macs']).to be_nil
              end
            end
          end

          describe 'broker_client_max_async_poll_interval_seconds config' do
            it 'defaults to 86400 seconds' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['broker_client_max_async_poll_interval_seconds']).to eq(86_400)
            end

            context 'when set in the manifest' do
              before do
                merged_manifest_properties['cc']['broker_client_max_async_poll_interval_seconds'] = 3600
              end

              it 'renders the value from the manifest' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['broker_client_max_async_poll_interval_seconds']).to eq(3600)
              end
            end
          end

          describe 'broker_client_response_parser config' do
            context 'when nothing is configured' do
              it 'renders default values' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['broker_client_response_parser']['log_errors']).to be(false)
                expect(template_hash['broker_client_response_parser']['log_validators']).to be(false)
                expect(template_hash['broker_client_response_parser']['log_response_fields']).to eq({})
              end
            end

            context 'when config values are provided' do
              it 'renders the corresponding Cloud Controller config' do
                merged_manifest_properties['cc']['broker_client_response_parser'] = {
                  'log_errors' => true,
                  'log_validators' => true,
                  'log_response_fields' => { 'a' => ['b'] }
                }
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['broker_client_response_parser']['log_errors']).to be(true)
                expect(template_hash['broker_client_response_parser']['log_validators']).to be(true)
                expect(template_hash['broker_client_response_parser']['log_response_fields']).to eq({ 'a' => ['b'] })
              end
            end
          end

          describe 'webserver config' do
            it 'uses Puma by default' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['webserver']).to eq('puma')
            end
          end

          describe 'valkey config' do
            it 'renders the valkey socket into the ccng config' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['redis']['socket']).to eq('/var/vcap/data/valkey/valkey.sock')
            end
          end

          describe 'max_total_results' do
            context "when 'cc.renderer.max_total_results' is set" do
              it 'renders max_total_results into the ccng config' do
                merged_manifest_properties['cc'].store('renderer', { 'max_total_results' => 1000 })
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['renderer']['max_total_results']).to eq(1000)
              end
            end

            context "when 'cc.renderer.max_total_results' is not set (default)" do
              it 'does not render max_total_results into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['renderer']).not_to have_key(:max_total_results)
              end
            end
          end

          describe 'legacy_md5_buildpack_paths_enabled' do
            context 'when legacy md5 buildpack paths are enabled' do
              before do
                merged_manifest_properties['cc']['legacy_md5_buildpack_paths_enabled'] = true
              end

              it 'renders the correct value into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['staging']['legacy_md5_buildpack_paths_enabled']).to be(true)
              end
            end

            context 'when legacy md5 buildpack paths are disabled' do
              before do
                merged_manifest_properties['cc']['legacy_md5_buildpack_paths_enabled'] = false
              end

              it 'renders the correct value into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['staging']['legacy_md5_buildpack_paths_enabled']).to be(false)
              end
            end
          end

          describe 'max_db_connections_per_process' do
            context "when 'cc.puma.max_db_connections_per_process' is set" do
              before do
                merged_manifest_properties['cc']['puma'] = { 'max_db_connections_per_process' => 10 }
              end

              it 'renders the correct value into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['puma']['max_db_connections_per_process']).to be(10)
              end
            end

            context 'when cc.puma.max_db_connections_per_process is not set' do
              it 'does not render max_db_connections_per_process into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['puma']).not_to have_key(:max_db_connections_per_process)
              end
            end
          end

          describe 'warn_if_below_min_cli_version' do
            context "when 'cc.warn_if_below_min_cli_version' is set" do
              before { merged_manifest_properties['cc']['warn_if_below_min_cli_version'] = true }

              it 'renders `true` into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['warn_if_below_min_cli_version']).to be(true)
              end
            end

            context 'when warn_if_below_min_cli_version is not set' do
              it 'renders `false` into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['warn_if_below_min_cli_version']).to be(false)
              end
            end
          end

          describe 'migration_psql_worker_memory_kb' do
            context "when 'ccdb.migration_psql_worker_memory_kb' is present" do
              before do
                merged_manifest_properties['ccdb']['migration_psql_worker_memory_kb'] = 1234
              end

              it 'renders the correct value into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['db']['migration_psql_worker_memory_kb']).to eq(1234)
              end
            end

            context "when 'ccdb.migration_psql_worker_memory_kb' is not present" do
              it 'does not render migration_psql_worker_memory_kb into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['db']).not_to have_key(:migration_psql_worker_memory_kb)
              end
            end
          end

          describe 'enable_dynamic_job_priorities' do
            context "when 'enable_dynamic_job_priorities' is set to true" do
              before do
                merged_manifest_properties['cc']['jobs'] = { 'enable_dynamic_job_priorities' => true }
              end

              it 'renders true into ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['enable_dynamic_job_priorities']).to be(true)
              end
            end

            context "when 'enable_dynamic_job_priorities' is not set" do
              it 'renders false into ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['enable_dynamic_job_priorities']).to be(false)
              end
            end
          end

          describe 'cc_jobs_queues' do
            context 'when cc.jobs.queues is not set' do
              it 'does not render ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['queues']).to eq({})
              end
            end

            context  "when 'cc.jobs.queues.cc_generic.timeout_in_seconds' is set" do
              before { merged_manifest_properties['cc']['jobs'] = { 'queues' => { 'cc_generic' => { 'timeout_in_seconds' => 10 } } } }

              it 'renders the correct value into the ccng config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['queues']['cc_generic']['timeout_in_seconds']).to eq(10)
              end
            end
          end

          describe 'cc.jobs.read_ahead' do
            context 'when cc.jobs.read_ahead is set to 5' do
              it 'renders read_ahead into ccng config' do
                merged_manifest_properties['cc']['jobs'] = { 'read_ahead' => 5 }
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['jobs']['read_ahead']).to be(5)
              end
            end
          end

          describe 'allow_user_creation_by_org_manager' do
            context 'when it is not set' do
              it 'does not render into the config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['allow_user_creation_by_org_manager']).to be_nil
              end
            end

            context 'when it is set to false' do
              before do
                merged_manifest_properties['cc']['allow_user_creation_by_org_manager'] = false
              end

              it 'renders it as false' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['allow_user_creation_by_org_manager']).to be(false)
              end
            end

            context 'when it is set to true' do
              before do
                merged_manifest_properties['cc']['allow_user_creation_by_org_manager'] = true
              end

              it 'renders it as true' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['allow_user_creation_by_org_manager']).to be(true)
              end
            end
          end

          describe 'uaa.clients.cloud_controller_shadow_user_creation.secret' do
            context 'when it is not set' do
              it 'does not render the client into the config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['uaa']['clients']).to be_nil
              end
            end

            context 'when it is set' do
              before do
                merged_manifest_properties['uaa']['clients'].merge!({ 'cloud_controller_shadow_user_creation' => { 'secret' => 'super-secret' } })
              end

              it 'renders the client and secret into the config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                client = template_hash['uaa']['clients'].find { |client_config| client_config['name'] == 'cloud_controller_shadow_user_creation' }
                expect(client['id']).to eq('cloud_controller_shadow_user_creation')
                expect(client['secret']).to eq('super-secret')
              end
            end
          end

          describe 'enable_ipv6' do
            context 'when it is not set' do
              it 'does not render into the config' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['enable_ipv6']).to be_nil
              end
            end

            context 'when it is set to false' do
              before do
                merged_manifest_properties['cc']['enable_ipv6'] = false
              end

              it 'renders it as false' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['enable_ipv6']).to be(false)
              end
            end

            context 'when it is set to true' do
              before do
                merged_manifest_properties['cc']['enable_ipv6'] = true
              end

              it 'renders it as true' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['enable_ipv6']).to be(true)
              end
            end
          end

          describe 'default_app_lifecycle' do
            context 'when it is not set' do
              it 'defaults to buildpack' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['default_app_lifecycle']).to eq('buildpack')
              end
            end

            context 'when it is set to buildpack' do
              before do
                merged_manifest_properties['cc']['default_app_lifecycle'] = 'buildpack'
              end

              it 'renders it as buildpack' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['default_app_lifecycle']).to eq('buildpack')
              end
            end

            context 'when it is set to cnb' do
              before do
                merged_manifest_properties['cc']['default_app_lifecycle'] = 'cnb'
              end

              it 'renders it as cnb' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['default_app_lifecycle']).to eq('cnb')
              end
            end
          end

          context 'with max_service_credential_bindings_per_app_service_instance parameter' do
            it 'defaults to 5' do
              template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(template_hash['max_service_credential_bindings_per_app_service_instance']).to eq(5)
            end

            context 'when set in the manifest' do
              before { merged_manifest_properties['cc']['max_service_credential_bindings_per_app_service_instance'] = 3 }

              it 'renders the value from the manifest' do
                template_hash = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
                expect(template_hash['max_service_credential_bindings_per_app_service_instance']).to eq(3)
              end
            end
          end

          describe 'storage_cli_config_file_* paths' do
            let(:template) { job.template('config/cloud_controller_ng.yml') }

            it 'renders absolute paths for all four scope files' do
              yaml = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              expect(yaml['storage_cli_config_file_droplets']).to eq('/var/vcap/jobs/cloud_controller_ng/config/storage_cli_config_droplets.json')
              expect(yaml['storage_cli_config_file_packages']).to eq('/var/vcap/jobs/cloud_controller_ng/config/storage_cli_config_packages.json')
              expect(yaml['storage_cli_config_file_buildpacks']).to eq('/var/vcap/jobs/cloud_controller_ng/config/storage_cli_config_buildpacks.json')
              expect(yaml['storage_cli_config_file_resource_pool']).to eq('/var/vcap/jobs/cloud_controller_ng/config/storage_cli_config_resource_pool.json')
            end
          end

          describe 'webdav_config removal' do
            let(:template) { job.template('config/cloud_controller_ng.yml') }

            it 'does not render webdav_config for any blobstore scope' do
              yaml = YAML.safe_load(template.render(merged_manifest_properties, consumes: links))
              %w[packages droplets buildpacks resource_pool].each do |scope|
                expect(yaml[scope]).not_to have_key('webdav_config')
              end
            end
          end
        end
      end
    end
  end
end
